import CryptoKit
import Foundation

/// One record from Home Assistant's `config/device_registry/list`.
public struct HADevice: Codable, Sendable, Equatable {
    public let id: String
    public let name: String?
    public let manufacturer: String?
    public let model: String?
    public let area_id: String?
    /// `[domain, value]` pairs, e.g. `["meross_lan", "2008310402748790827848e1e92f8b5f"]`.
    public let identifiers: [[String]]?
    /// `[type, value]` pairs, e.g. `["mac", "48:e1:e9:2f:8b:5f"]`.
    public let connections: [[String]]?

    public init(id: String, name: String?, manufacturer: String?, model: String?,
                area_id: String?, identifiers: [[String]]? = nil, connections: [[String]]? = nil) {
        self.id = id
        self.name = name
        self.manufacturer = manufacturer
        self.model = model
        self.area_id = area_id
        self.identifiers = identifiers
        self.connections = connections
    }
}

/// One record from `config/area_registry/list`.
public struct HAArea: Codable, Sendable, Equatable {
    public let area_id: String
    public let name: String

    public init(area_id: String, name: String) {
        self.area_id = area_id
        self.name = name
    }
}

/// One record from `config/entity_registry/list`. Only the fields the
/// mapper needs: the entity's domain, its device, where it came from, and
/// whether it is disabled.
public struct HAEntity: Codable, Sendable, Equatable {
    public let entity_id: String
    public let device_id: String?
    public let platform: String
    public let disabled_by: String?

    public init(entity_id: String, device_id: String?, platform: String, disabled_by: String? = nil) {
        self.entity_id = entity_id
        self.device_id = device_id
        self.platform = platform
        self.disabled_by = disabled_by
    }

    /// `light` in `light.kitchen`, `""` when the id has no domain.
    public var domain: String {
        String(entity_id.split(separator: ".", maxSplits: 1).first ?? "")
    }
}

/// The three registry lists one discovery run fetches.
public struct HomeAssistantSnapshot: Sendable {
    public let devices: [HADevice]
    public let areas: [HAArea]
    public let entities: [HAEntity]

    public init(devices: [HADevice], areas: [HAArea], entities: [HAEntity]) {
        self.devices = devices
        self.areas = areas
        self.entities = entities
    }
}

/// Turns a WebSocket host setting into the URL the client connects to.
/// Accepts a bare `host:port`, an `http(s)://` URL, or a full `ws(s)://`
/// URL, with or without a trailing slash or `/api/websocket` suffix.
public enum HomeAssistantURL {
    public static func webSocketURL(host: String) -> URL? {
        var text = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        var scheme = "ws"
        if text.hasPrefix("https://") {
            scheme = "wss"
            text = String(text.dropFirst("https://".count))
        } else if text.hasPrefix("http://") {
            text = String(text.dropFirst("http://".count))
        } else if text.hasPrefix("wss://") {
            scheme = "wss"
            text = String(text.dropFirst("wss://".count))
        } else if text.hasPrefix("ws://") {
            text = String(text.dropFirst("ws://".count))
        }
        while text.hasSuffix("/") { text.removeLast() }
        if text.hasSuffix("/api/websocket") { text = String(text.dropLast("/api/websocket".count)) }
        guard !text.isEmpty, !text.contains(" "), !text.contains("/") else { return nil }
        return URL(string: "\(scheme)://\(text)/api/websocket")
    }
}

/// Pure mapping from Home Assistant registry records to the vault's
/// `DiscoveredDevice`. No networking, no storage, so it unit tests without
/// a Home Assistant server or a screen.
public enum HomeAssistantMapper {
    /// Platforms that only ever expose infrastructure, not accessories:
    /// the host itself, the supervisor and add-ons, HACS front-end pieces,
    /// phones, the sun and weather services, and virtual helpers.
    public static let infrastructurePlatforms: Set<String> = [
        "automation", "backup", "dnsip", "dwains_dashboard", "google_generative_ai_conversation",
        "google_translate", "group", "hassio", "input_button", "llmvision", "local_ip",
        "marketplace", "met", "min_max", "mobile_app", "openweathermap", "person",
        "proxmoxve", "script", "shopping_list", "sun", "switch_as_x", "wake_on_lan", "wyoming",
    ]

    /// Domains a physical accessory can expose. `sensor` is included: a
    /// temperature or motion sensor is a real accessory, and the platform
    /// blocklist keeps host-metric sensors out.
    public static let physicalDomains: Set<String> = [
        "binary_sensor", "button", "camera", "climate", "cover", "fan", "humidifier",
        "light", "lock", "media_player", "remote", "sensor", "switch", "vacuum",
    ]

    /// One stable key per physical device. The same bulb appears twice when
    /// two integrations report it (Meross cloud `#BASE:<serial>` and Meross
    /// LAN `<serial>`), so the `#BASE:` prefix is stripped; a MAC address is
    /// the next best key, and the Home Assistant device id is the fallback
    /// when a device carries no hardware identifier at all.
    public static func dedupeKey(for device: HADevice) -> String {
        for pair in device.identifiers ?? [] where pair.count >= 2 {
            let value = pair[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            return value.hasPrefix("#BASE:") ? String(value.dropFirst("#BASE:".count)) : value
        }
        for pair in device.connections ?? [] where pair.count >= 2 {
            let value = pair[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            return value
        }
        return "ha-device:" + device.id
    }

    /// A UUID derived from the dedupe key, so the same Home Assistant device
    /// maps to the same vault row on every discovery run. SHA-256 of the key,
    /// laid out as a version 5 UUID.
    public static func uuid(forKey key: String) -> UUID {
        var digest = Array(SHA256.hash(data: Data("homeassistant:\(key)".utf8)))
        digest[6] = (digest[6] & 0x0F) | 0x50
        digest[8] = (digest[8] & 0x3F) | 0x80
        return digest.withUnsafeBytes { UUID(uuid: $0.load(as: uuid_t.self)) }
    }

    /// Whether a registry device is an accessory worth offering. Service
    /// devices (the host, the sun, a forecast), integration toggles, and
    /// devices with no usable entity are left out.
    public static func isDiscoverable(_ device: HADevice, domains: Set<String>, platforms: Set<String>) -> Bool {
        let cleanName = ItemTitle.clean(device.name ?? "")
        guard !cleanName.isEmpty, cleanName != "New Item" else { return false }
        guard !domains.isEmpty, !domains.isDisjoint(with: physicalDomains) else { return false }
        guard !platforms.isEmpty, !platforms.isSubset(of: infrastructurePlatforms) else { return false }
        if device.manufacturer?.lowercased() == "home assistant" { return false }
        if let model = device.model?.lowercased(), model == "integration" || model == "plugin" { return false }
        return true
    }

    /// The vault category for a device, from the domains its entities use
    /// plus name and model hints. Checked most specific first.
    public static func category(domains: Set<String>, name: String, model: String?) -> AccessoryCategory {
        let haystack = (name + " " + (model ?? "")).lowercased()
        if domains.contains("lock") { return .lock }
        if domains.contains("camera") { return .camera }
        if domains.contains("climate") { return .thermostat }
        if haystack.contains("bridge") || haystack.contains("hub") { return .bridge }
        if domains.contains("media_player") { return haystack.contains("homepod") ? .other : .tv }
        if domains.contains("light") { return .lightBulb }
        if domains.contains("switch") {
            if haystack.contains("plug") || haystack.contains("outlet") { return .outlet }
            if haystack.contains("switch") || haystack.contains("dimmer") { return .wallSwitch }
            return .outlet
        }
        if domains.contains("binary_sensor") || domains.contains("sensor") { return .sensor }
        return .other
    }

    /// The whole discovery run: filter, dedupe, map, and sort by name.
    /// When two records are the same physical device, the one with an area
    /// wins, then the one with more entities; domains and platforms merge.
    public static func discover(snapshot: HomeAssistantSnapshot) -> [DiscoveredDevice] {
        let areas = Dictionary(uniqueKeysWithValues: snapshot.areas.map { ($0.area_id, $0.name) })
        var domainsByDevice: [String: Set<String>] = [:]
        var platformsByDevice: [String: Set<String>] = [:]
        var entityCountByDevice: [String: Int] = [:]
        for entity in snapshot.entities where entity.disabled_by == nil {
            guard let deviceID = entity.device_id else { continue }
            domainsByDevice[deviceID, default: []].insert(entity.domain)
            platformsByDevice[deviceID, default: []].insert(entity.platform)
            entityCountByDevice[deviceID, default: 0] += 1
        }
        var merged: [String: (device: HADevice, domains: Set<String>, platforms: Set<String>, entities: Int)] = [:]
        for device in snapshot.devices {
            let domains = domainsByDevice[device.id] ?? []
            let platforms = platformsByDevice[device.id] ?? []
            guard isDiscoverable(device, domains: domains, platforms: platforms) else { continue }
            let key = dedupeKey(for: device)
            let count = entityCountByDevice[device.id] ?? 0
            if let existing = merged[key] {
                let preferNew = (existing.device.area_id == nil && device.area_id != nil)
                    || (existing.device.area_id == nil && device.area_id == nil && count > existing.entities)
                merged[key] = (
                    device: preferNew ? device : existing.device,
                    domains: existing.domains.union(domains),
                    platforms: existing.platforms.union(platforms),
                    entities: max(existing.entities, count)
                )
            } else {
                merged[key] = (device: device, domains: domains, platforms: platforms, entities: count)
            }
        }
        return merged.values.map { entry in
            let device = entry.device
            let name = ItemTitle.clean(device.name ?? "")
            return DiscoveredDevice(
                uuid: uuid(forKey: dedupeKey(for: device)),
                name: name,
                homeName: nil,
                roomName: device.area_id.flatMap { areas[$0] },
                category: category(domains: entry.domains, name: name, model: device.model)
            )
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
