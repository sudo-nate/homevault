import Foundation
import Testing
@testable import HomeVaultKit

@Test("No Home Access shows the permission state even with cached devices")
func permissionWinsOverDevices() {
    let device = DiscoveredDevice(uuid: UUID(), name: "Lamp", homeName: nil, roomName: nil, category: .lightBulb)
    #expect(NewDevicesViewState.resolve(access: .denied, visibleDevices: [device], isSearching: false)
            == .permissionRequired)
    #expect(NewDevicesViewState.resolve(access: .notDetermined, visibleDevices: [device], isSearching: false)
            == .permissionRequired)
}

@Test("Searching wins over every other state")
func searchingWins() {
    #expect(NewDevicesViewState.resolve(access: .denied, visibleDevices: [], isSearching: true) == .searching)
}

@Test("Authorized with no devices shows the empty state")
func authorizedEmpty() {
    #expect(NewDevicesViewState.resolve(access: .authorized, visibleDevices: [], isSearching: false) == .empty)
}

@Test("Authorized devices are listed")
func authorizedDevices() {
    let device = DiscoveredDevice(uuid: UUID(), name: "Lamp", homeName: "cockloft",
                                  roomName: "Bedroom", category: .lightBulb)
    #expect(NewDevicesViewState.resolve(access: .authorized, visibleDevices: [device], isSearching: false)
            == .devices([device]))
}
