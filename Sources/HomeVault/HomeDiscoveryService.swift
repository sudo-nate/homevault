import Foundation
import HomeVaultKit
import Observation

/// Owns the state of live discovery. Home Assistant is the live source:
/// `HMHomeManager` is in the Mac Catalyst SDK only, so this native macOS
/// target cannot call it. The service asks Home Assistant for its device,
/// area, and entity registries over a WebSocket, maps them with
/// `HomeAssistantMapper`, and calls `apply(_:)`; nothing in the views or
/// the vault changes. When Home Assistant is not configured or cannot be
/// reached, the app keeps working offline with its local data.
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
    /// Set when discovery cannot run, with the sentence the New Devices
    /// empty state and Settings show.
    private(set) var unavailableReason: String?

    /// Called with the fresh list after a live run, so AppModel can import
    /// it into the vault.
    var onDiscovered: (([DiscoveredDevice]) -> Void)?

    private let mode: Mode
    private let settings: HomeAssistantSettings
    private let client: HomeAssistantClient
    private var task: Task<Void, Never>?

    init(mode: Mode = .fromEnvironment,
         settings: HomeAssistantSettings = HomeAssistantSettings(),
         client: HomeAssistantClient = HomeAssistantClient()) {
        self.mode = mode
        self.settings = settings
        self.client = client
    }

    func start() {
        switch mode {
        case .live:
            refresh()
        case .denied:
            access = .denied
            unavailableReason = "Home Access is not granted."
        case .granted:
            access = .authorized
        }
    }

    /// Asks Home Assistant for its devices now. In the test modes there is
    /// no server to ask, so this just repeats `start()`.
    func refresh() {
        guard mode == .live else {
            start()
            return
        }
        task?.cancel()
        guard settings.isConfigured, let token = settings.token else {
            access = .denied
            discovered = []
            unavailableReason = "Add your Home Assistant host and token in Settings to discover devices."
            return
        }
        isSearching = true
        access = .searching
        unavailableReason = nil
        let host = settings.host
        task = Task {
            do {
                let snapshot = try await client.fetchSnapshot(host: host, token: token)
                let devices = HomeAssistantMapper.discover(snapshot: snapshot)
                apply(access: .authorized, discovered: devices)
                onDiscovered?(devices)
            } catch {
                guard !Task.isCancelled else { return }
                access = .denied
                discovered = []
                unavailableReason = (error as? HomeAssistantError)?.reason
                    ?? "Could not reach Home Assistant."
                isSearching = false
            }
        }
    }

    /// The seam a live adapter calls with real devices.
    func apply(access: HomeAccessStatus, discovered: [DiscoveredDevice]) {
        self.access = access
        self.discovered = discovered
        self.isSearching = false
    }

    /// Test and snapshot hook: a known state without calling any system API.
    func setTestState(access: HomeAccessStatus, devices: [DiscoveredDevice] = [], reason: String? = nil) {
        guard mode != .live else { return }
        self.access = access
        self.discovered = devices
        self.unavailableReason = reason
        self.isSearching = false
    }
}
