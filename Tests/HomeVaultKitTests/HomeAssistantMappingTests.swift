import Foundation
import Testing
@testable import HomeVaultKit

// A small registry modeled on the real Home Assistant data (Dec 2026):
// a Meross bulb reported twice (cloud + LAN), a Hue bridge, a HomePod,
// a Proxmox host, and a HACS plugin toggle.
private func fixture() -> HomeAssistantSnapshot {
    let areas = [
        HAArea(area_id: "living_room", name: "Living Room"),
        HAArea(area_id: "bedroom", name: "Bedroom"),
    ]
    let devices = [
        HADevice(id: "cloud-bulb", name: "Smart Bulb", manufacturer: "Meross", model: "msl120d 7.0.0",
                 area_id: nil, identifiers: [["meross_cloud", "#BASE:2008310402748790827848e1e92f8b5f"]]),
        HADevice(id: "lan-bulb", name: "Smart Bulb", manufacturer: "Meross", model: "msl120d-us",
                 area_id: "bedroom", identifiers: [["meross_lan", "2008310402748790827848e1e92f8b5f"]],
                 connections: [["mac", "48:e1:e9:2f:8b:5f"]]),
        HADevice(id: "hue", name: "Hue Bridge", manufacturer: "Signify Netherlands B.V.", model: "Hue Bridge",
                 area_id: nil),
        HADevice(id: "homepod", name: "Living Room", manufacturer: "Apple", model: "HomePod Mini",
                 area_id: "living_room"),
        HADevice(id: "pve", name: "pve", manufacturer: "Proxmox", model: "PVE Node",
                 area_id: nil),
        HADevice(id: "card", name: "Mushroom", manufacturer: "piitaya", model: "plugin",
                 area_id: nil),
        HADevice(id: "core", name: "Home Assistant Core", manufacturer: "Home Assistant",
                 model: "Home Assistant Core", area_id: nil),
        HADevice(id: "plug", name: "Kitchen Nook Smart Plug", manufacturer: "Meross", model: "mss120br",
                 area_id: nil, identifiers: [["meross_lan", "2007139946024890819148e1e92440fc"]]),
        HADevice(id: "unnamed", name: nil, manufacturer: "Meross", model: "msl120d",
                 area_id: nil),
    ]
    let entities = [
        HAEntity(entity_id: "light.smart_bulb", device_id: "cloud-bulb", platform: "meross_cloud"),
        HAEntity(entity_id: "light.smart_bulb_2", device_id: "lan-bulb", platform: "meross_lan"),
        HAEntity(entity_id: "sensor.smart_bulb_power", device_id: "lan-bulb", platform: "meross_lan"),
        HAEntity(entity_id: "sensor.hue_bridge", device_id: "hue", platform: "hue"),
        HAEntity(entity_id: "media_player.living_room", device_id: "homepod", platform: "apple_tv"),
        HAEntity(entity_id: "binary_sensor.pve_up", device_id: "pve", platform: "proxmoxve"),
        HAEntity(entity_id: "sensor.pve_cpu", device_id: "pve", platform: "proxmoxve"),
        HAEntity(entity_id: "switch.mushroom", device_id: "card", platform: "marketplace"),
        HAEntity(entity_id: "sensor.core_version", device_id: "core", platform: "hassio"),
        HAEntity(entity_id: "switch.kitchen_plug", device_id: "plug", platform: "meross_lan"),
        HAEntity(entity_id: "light.unnamed", device_id: "unnamed", platform: "meross_lan"),
    ]
    return HomeAssistantSnapshot(devices: devices, areas: areas, entities: entities)
}

@Test("The same hardware key always maps to the same UUID")
func deterministicUUID() {
    let first = HomeAssistantMapper.uuid(forKey: "2008310402748790827848e1e92f8b5f")
    let second = HomeAssistantMapper.uuid(forKey: "2008310402748790827848e1e92f8b5f")
    #expect(first == second)
    #expect(first != HomeAssistantMapper.uuid(forKey: "another-serial"))
    let text = first.uuidString
    #expect(text[text.index(text.startIndex, offsetBy: 14)] == "5")
}

@Test("Cloud and LAN records for one bulb share a dedupe key")
func dedupeKeyStripsBasePrefix() {
    let cloud = HADevice(id: "a", name: "Bulb", manufacturer: "Meross", model: nil, area_id: nil,
                         identifiers: [["meross_cloud", "#BASE:ABC123"]])
    let lan = HADevice(id: "b", name: "Bulb", manufacturer: "Meross", model: nil, area_id: nil,
                       identifiers: [["meross_lan", "ABC123"]])
    #expect(HomeAssistantMapper.dedupeKey(for: cloud) == HomeAssistantMapper.dedupeKey(for: lan))
    #expect(HomeAssistantMapper.dedupeKey(for: cloud) == "ABC123")
    let macOnly = HADevice(id: "c", name: "Bulb", manufacturer: "Meross", model: nil, area_id: nil,
                           connections: [["mac", "48:e1:e9:2f:8b:5f"]])
    #expect(HomeAssistantMapper.dedupeKey(for: macOnly) == "48:e1:e9:2f:8b:5f")
}

@Test("Host, plugin, unnamed, and infrastructure-only devices are left out")
func filtering() {
    let found = HomeAssistantMapper.discover(snapshot: fixture())
    let names = found.map(\.name)
    #expect(!names.contains("pve"))
    #expect(!names.contains("Mushroom"))
    #expect(!names.contains("Home Assistant Core"))
    #expect(!names.contains("New Item"))
    #expect(names.contains("Smart Bulb"))
    #expect(names.contains("Hue Bridge"))
    #expect(names.contains("Living Room"))
    #expect(names.contains("Kitchen Nook Smart Plug"))
}

@Test("One physical bulb reported twice becomes one discovered device, with its room")
func dedupeMergesCloudAndLAN() {
    let found = HomeAssistantMapper.discover(snapshot: fixture())
    let bulbs = found.filter { $0.name == "Smart Bulb" }
    #expect(bulbs.count == 1)
    #expect(bulbs.first?.roomName == "Bedroom")
    #expect(bulbs.first?.category == .lightBulb)
}

@Test("Categories come from domains first, then name and model hints")
func categoryMapping() {
    #expect(HomeAssistantMapper.category(domains: ["light"], name: "Bulb", model: nil) == .lightBulb)
    #expect(HomeAssistantMapper.category(domains: ["media_player"], name: "LG-TV", model: nil) == .tv)
    #expect(HomeAssistantMapper.category(domains: ["media_player"], name: "Living Room", model: "HomePod Mini") == .other)
    #expect(HomeAssistantMapper.category(domains: ["switch"], name: "Plug", model: "mss120br") == .outlet)
    #expect(HomeAssistantMapper.category(domains: ["switch"], name: "Hall Switch", model: nil) == .wallSwitch)
    #expect(HomeAssistantMapper.category(domains: ["binary_sensor"], name: "Motion", model: nil) == .sensor)
    #expect(HomeAssistantMapper.category(domains: ["sensor"], name: "Hue Bridge", model: "Hue Bridge") == .bridge)
    #expect(HomeAssistantMapper.category(domains: ["lock"], name: "Front Door", model: nil) == .lock)
    #expect(HomeAssistantMapper.category(domains: ["climate"], name: "Thermostat", model: nil) == .thermostat)
    #expect(HomeAssistantMapper.category(domains: ["camera"], name: "Cam", model: nil) == .camera)
    #expect(HomeAssistantMapper.category(domains: ["remote"], name: "Remote", model: nil) == .other)
}

@Test("Discovery sorts by name and keeps Home Assistant out of the home name")
func discoveryShape() {
    let found = HomeAssistantMapper.discover(snapshot: fixture())
    #expect(found.count == 4)
    #expect(found.map(\.name) == found.map(\.name).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
    #expect(found.allSatisfy { $0.homeName == nil })
    #expect(found.first { $0.name == "Living Room" }?.roomName == "Living Room")
    #expect(found.first { $0.name == "Kitchen Nook Smart Plug" }?.roomName == nil)
    #expect(found.first { $0.name == "Kitchen Nook Smart Plug" }?.category == .outlet)
}

@Test("Host strings build the WebSocket URL in every accepted form")
func webSocketURL() {
    #expect(HomeAssistantURL.webSocketURL(host: "homeassistant.local:8123")?.absoluteString
            == "ws://homeassistant.local:8123/api/websocket")
    #expect(HomeAssistantURL.webSocketURL(host: "http://10.0.0.191:8123")?.absoluteString
            == "ws://10.0.0.191:8123/api/websocket")
    #expect(HomeAssistantURL.webSocketURL(host: "https://ha.example.com")?.absoluteString
            == "wss://ha.example.com/api/websocket")
    #expect(HomeAssistantURL.webSocketURL(host: "ws://10.0.0.191:8123/api/websocket/")?.absoluteString
            == "ws://10.0.0.191:8123/api/websocket")
    #expect(HomeAssistantURL.webSocketURL(host: "") == nil)
    #expect(HomeAssistantURL.webSocketURL(host: "has space:8123") == nil)
    #expect(HomeAssistantURL.webSocketURL(host: "host:8123/extra") == nil)
}

@Test("Registry JSON decodes into the mapper's records")
func registryDecoding() throws {
    let deviceJSON = """
    {"id": "abc", "name": "Lamp", "manufacturer": "Meross", "model": "msl120d",
     "area_id": "bedroom", "identifiers": [["meross_lan", "ABC"]],
     "connections": [["mac", "48:e1:e9:2f:8b:5f"]]}
    """.data(using: .utf8)!
    let device = try JSONDecoder().decode(HADevice.self, from: deviceJSON)
    #expect(device.name == "Lamp")
    #expect(HomeAssistantMapper.dedupeKey(for: device) == "ABC")
    let entityJSON = """
    {"entity_id": "light.lamp", "device_id": "abc", "platform": "meross_lan", "disabled_by": null}
    """.data(using: .utf8)!
    let entity = try JSONDecoder().decode(HAEntity.self, from: entityJSON)
    #expect(entity.domain == "light")
    #expect(entity.disabled_by == nil)
}
