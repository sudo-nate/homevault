import Foundation
import HomeVaultKit
import Observation

/// Owns the state of Apple Home discovery. The macOS SwiftPM target has no
/// HomeKit framework: `HMHomeManager` ships in the Mac Catalyst SDK only, which
/// is why the brief puts live discovery in version two.
///
/// This build provides the seam and the complete permission UX. A Catalyst
/// target can implement `AppleHomeAdapter` against `HMHomeManager`, map its
/// accessories to `DiscoveredDevice`, and call `apply(_:)` below; nothing in
/// the views or the vault changes.
@Observable
@MainActor
final class HomeDiscoveryService {
    enum Mode: String {
        case live, granted, denied

        static var fromEnvironment: Mode {
            Mode(rawValue: ProcessInfo.processInfo.environment["APP_HOME_ACCESS"] ?? "") ?? .live
        }
    }

    private(set) var access: HomeAccessStatus = .notDetermined
    private(set) var discovered: [DiscoveredDevice] = []
    private(set) var isSearching = false
    /// Set when the live adapter cannot run in this build.
    private(set) var unavailableReason: String?

    private let mode: Mode

    init(mode: Mode = .fromEnvironment) {
        self.mode = mode
    }

    func start() {
        switch mode {
        case .live:
            access = .denied
            unavailableReason = "Live Apple Home discovery needs a Mac Catalyst build of HomeVault."
        case .denied:
            access = .denied
            unavailableReason = "Home Access is not granted."
        case .granted:
            access = .authorized
        }
    }

    /// The seam a Catalyst adapter calls with real devices.
    func apply(access: HomeAccessStatus, discovered: [DiscoveredDevice]) {
        self.access = access
        self.discovered = discovered
        self.isSearching = false
    }

    /// Test and snapshot hook: a known state without calling any system API.
    func setTestState(access: HomeAccessStatus, devices: [DiscoveredDevice] = []) {
        guard mode != .live else { return }
        self.access = access
        self.discovered = devices
        self.isSearching = false
    }
}
