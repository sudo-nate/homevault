import Foundation

/// An accessory a live source reports that the vault has no Setup Code for yet.
public struct DiscoveredDevice: Sendable, Equatable {
    public let uuid: UUID
    public let name: String
    public let homeName: String?
    public let roomName: String?
    public let category: AccessoryCategory

    public init(uuid: UUID, name: String, homeName: String?, roomName: String?, category: AccessoryCategory) {
        self.uuid = uuid
        self.name = name
        self.homeName = homeName
        self.roomName = roomName
        self.category = category
    }
}

public enum HomeAccessStatus: String, Sendable, Equatable {
    case notDetermined
    case searching
    case authorized
    case denied
}

/// One place that decides what New Devices says. Kept out of the view so the
/// permission state can be unit tested without HomeKit or a screen.
public enum NewDevicesViewState: Sendable, Equatable {
    case searching
    case permissionRequired
    case empty
    case devices([DiscoveredDevice])

    public static func resolve(access: HomeAccessStatus,
                               visibleDevices: [DiscoveredDevice],
                               isSearching: Bool) -> NewDevicesViewState {
        if isSearching { return .searching }
        if access == .denied || access == .notDetermined { return .permissionRequired }
        if visibleDevices.isEmpty { return .empty }
        return .devices(visibleDevices)
    }
}
