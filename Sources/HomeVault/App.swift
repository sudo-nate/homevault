import AppKit
import SwiftData
import SwiftUI

// HomeVault
//   HomeVault                      the app
//   APP_STORE=<file> HomeVault     use another database (tests, experiments)
//   APP_SNAPSHOT=<dir> HomeVault   save a PNG of every sidebar page and Settings tab in light and dark mode, then quit
//   APP_SEED=1 HomeVault           fill an empty /tmp store with sample items (tools/snap.sh)
//   HomeVault --selftest           run the self-test on a /tmp store and quit with 0 or 1 (tools/selftest.sh)
//   APP_ACCENT=<id> HomeVault      run with another accent from Theme.all (UI/Theme.swift)
//   APP_GRID=1 HomeVault           draw the 8 pt grid and the layout probes over the window

@main
struct HomeVaultApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel(container: Store.makeContainer())
    @ObservedObject private var menu = MenuState.shared

    var body: some Scene {
        Window("HomeVault", id: "main") {
            ContentView()
                .environment(model)
                .themed()
                .overlay { if GridOverlay.enabled { GridOverlay() } }
                .frame(minWidth: 760, minHeight: 480)
        }
        .modelContainer(model.container)
        .defaultSize(width: 1100, height: 720)
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            ToolbarCommands()
            CommandGroup(replacing: .newItem) {
                Button("New Accessory") { model.requestNew() }
                    .keyboardShortcut("n")
                Button("Export As…") { BackupPanels.export(model: model) }
                Button("Import Backup…") { BackupPanels.importBackup(model: model) }
                Button("Export QR Sheet…") { model.pdfPreviewOpen = true }
            }
            CommandMenu("Accessories") {
                Button("Copy Setup Code") {
                    if let uuid = menu.selection { model.copyCode(uuid) }
                }
                .disabled(menu.selection == nil)
                .keyboardShortcut("c")
                Button("Find Accessory") { SearchFocus.shared.focus() }
                    .keyboardShortcut("f")
                Button("Pick a Device…") { model.pickerPresented = true }
                Button("Discover Devices") { model.refreshDiscovery() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Button("Delete Accessory") {
                    if let uuid = menu.selection { model.requestDelete(uuid) }
                }
                .disabled(menu.selection == nil)
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .themed()
        }
        .windowResizability(.contentSize)
    }
}

/// SwiftUI Commands do not observe @Observable models. Mirror the selection
/// into an ObservableObject so the Delete item enables as soon as a row is selected.
@MainActor
final class MenuState: ObservableObject {
    static let shared = MenuState()
    @Published private(set) var selection: UUID?

    func update(_ uuid: UUID?) {
        if selection != uuid { selection = uuid }
    }
}

/// Commands cannot set a view's @FocusState directly. A counter lets the
/// Find command ask the search field to take focus.
@MainActor
final class SearchFocus: ObservableObject {
    static let shared = SearchFocus()
    @Published private(set) var request = 0

    func focus() { request += 1 }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Started from a terminal, the process is not a foreground app yet.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// The self-test's result becomes the exit code, after a normal quit.
    func applicationWillTerminate(_ notification: Notification) {
        if SelfTest.requested { exit(SelfTest.exitCode) }
    }
}

/// Where the data lives: ~/Library/Application Support/HomeVault/HomeVault.store
enum Store {
    /// True when APP_STORE points somewhere else (tests, snapshots, seed data).
    static var isOverridden: Bool {
        !(ProcessInfo.processInfo.environment["APP_STORE"] ?? "").isEmpty
    }

    static var url: URL {
        if let path = ProcessInfo.processInfo.environment["APP_STORE"], !path.isEmpty {
            return URL(fileURLWithPath: path)
        }
        let dir = URL.applicationSupportDirectory.appending(path: "HomeVault", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "HomeVault.store")
    }

    static func makeContainer() -> ModelContainer {
        do {
            return try ModelContainer(
                for: Accessory.self, Home.self, Room.self,
                configurations: ModelConfiguration(url: url)
            )
        } catch {
            fatalError("Could not open the database at \(url.path): \(error)")
        }
    }
}
