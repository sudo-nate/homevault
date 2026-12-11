import AppKit
import Foundation
import HomeVaultKit
import SwiftData

/// A Home as the person named it. Rooms are kept as lightweight records with
/// a home id, so an accessory can hold its place without a relationship graph.
@Model
final class Home {
    var name: String
    var uuid: UUID = UUID()

    init(name: String) {
        self.name = name
    }
}

@Model
final class Room {
    var name: String
    var homeUUID: UUID?
    var uuid: UUID = UUID()

    init(name: String, homeUUID: UUID? = nil) {
        self.name = name
        self.homeUUID = homeUUID
    }
}

@Model
final class Accessory {
    var name: String
    var uuid: UUID = UUID()
    var createdAt: Date = Date.now

    var homeUUID: UUID?
    var roomUUID: UUID?
    var category: String = AccessoryCategory.none.rawValue
    var protocolRaw: String = "HomeKit"
    var inAppleHome: Bool = true
    var setupCode: String = ""

    var manufacturer: String = ""
    var model: String = ""
    var serialNumber: String = ""
    var notes: String = ""
    /// A free-form key/value bag. Empty for stores made before Custom Fields.
    var customFields: [String: String] = [:]

    init(name: String) {
        self.name = name
    }

    var categoryValue: AccessoryCategory { AccessoryCategory.from(category) }
    var protocolValue: PairingProtocol { PairingProtocol.from(protocolRaw) }
    var code: SetupCode? { SetupCodeParser.parse(setupCode) }
}

enum PairingProtocol: String, CaseIterable, Sendable, Identifiable {
    case homeKit = "HomeKit"
    case matter = "Matter"

    var id: String { rawValue }

    nonisolated static func from(_ raw: String) -> PairingProtocol {
        Self.allCases.first { $0.rawValue == raw } ?? .homeKit
    }
}

/// What the editor sheet works on. Everything is a value so Cancel can walk away.
struct AccessoryDraft: Sendable {
    var name: String = ""
    var homeUUID: UUID?
    var roomUUID: UUID?
    var category: AccessoryCategory = .none
    var pairingProtocol: PairingProtocol = .homeKit
    var inAppleHome: Bool = true
    var setupCode: String = ""
    var manufacturer: String = ""
    var model: String = ""
    var serialNumber: String = ""
    var notes: String = ""
    var customFields: [String: String] = [:]

    static func from(_ accessory: Accessory) -> AccessoryDraft {
        AccessoryDraft(name: accessory.name,
                       homeUUID: accessory.homeUUID,
                       roomUUID: accessory.roomUUID,
                       category: accessory.categoryValue,
                       pairingProtocol: accessory.protocolValue,
                       inAppleHome: accessory.inAppleHome,
                       setupCode: accessory.setupCode,
                       manufacturer: accessory.manufacturer,
                       model: accessory.model,
                       serialNumber: accessory.serialNumber,
                       notes: accessory.notes,
                       customFields: accessory.customFields)
    }
}

/// The sidebar pages. `home` carries an id so a renamed Home keeps its page.
enum SidebarItem: Hashable, Sendable {
    case newDevices
    case allAccessories
    case home(UUID)

    /// Stable across renames, and used for snapshots and logging.
    var id: String {
        switch self {
        case .newDevices: "newDevices"
        case .allAccessories: "allAccessories"
        case .home: "home"
        }
    }

    func title(homes: [Home]) -> String {
        switch self {
        case .newDevices: "New Devices"
        case .allAccessories: "All Accessories"
        case .home(let uuid): homes.first { $0.uuid == uuid }?.name ?? "Home"
        }
    }

    var symbol: String {
        switch self {
        case .newDevices: "exclamationmark.triangle"
        case .allAccessories: "square.grid.3x3"
        case .home: "building.2"
        }
    }
}

/// Enough of an accessory to put it back if someone undoes a delete.
struct AccessoryBackup: Sendable {
    let name: String
    let uuid: UUID
    let createdAt: Date
    let homeUUID: UUID?
    let roomUUID: UUID?
    let category: String
    let protocolRaw: String
    let inAppleHome: Bool
    let setupCode: String
    let manufacturer: String
    let model: String
    let serialNumber: String
    let notes: String
    let customFields: [String: String]

    init(_ accessory: Accessory) {
        name = accessory.name
        uuid = accessory.uuid
        createdAt = accessory.createdAt
        homeUUID = accessory.homeUUID
        roomUUID = accessory.roomUUID
        category = accessory.category
        protocolRaw = accessory.protocolRaw
        inAppleHome = accessory.inAppleHome
        setupCode = accessory.setupCode
        manufacturer = accessory.manufacturer
        model = accessory.model
        serialNumber = accessory.serialNumber
        notes = accessory.notes
        customFields = accessory.customFields
    }
}

/// The three choices in the Filter menu. `all` is checked on launch.
enum AccessoryFilter: String, CaseIterable, Sendable, Identifiable {
    case all
    case inAppleHome
    case notInAppleHome

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All"
        case .inAppleHome: "In Apple Home"
        case .notInAppleHome: "Not in Apple Home"
        }
    }
}

/// What the editor sheet is editing, kept in app state so commands can open it.
enum EditorTarget: Identifiable, Sendable, Equatable {
    case new
    case edit(UUID)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let uuid): uuid.uuidString
        }
    }
}

/// App-wide state shared by views, toolbar, and menu commands. It composes the
/// store (document operations) with navigation state; callers keep one object.
@Observable
@MainActor
final class AppModel {
    let container: ModelContainer
    let store: VaultStore
    let navigation: VaultNavigation
    let homeAssistant = HomeAssistantSettings()
    let homeAccess: HomeDiscoveryService

    /// The window's undo manager, supplied by ContentView, so Cmd+Z reverses a delete.
    var undoManager: UndoManager?

    // MARK: - Navigation forwards

    var sidebar: SidebarItem? {
        get { navigation.sidebar }
        set { navigation.sidebar = newValue }
    }
    var filter: AccessoryFilter {
        get { navigation.filter }
        set { navigation.filter = newValue }
    }
    var searchText: String {
        get { navigation.searchText }
        set { navigation.searchText = newValue }
    }
    var copyFeedback: Bool {
        get { navigation.copyFeedback }
        set { navigation.copyFeedback = newValue }
    }
    var customFieldNames: [String] {
        get { navigation.customFieldNames }
        set { navigation.customFieldNames = newValue }
    }
    var importMessage: String? {
        get { navigation.importMessage }
        set { navigation.importMessage = newValue }
    }
    var importMessagePresented: Bool {
        get { navigation.importMessagePresented }
        set { navigation.importMessagePresented = newValue }
    }
    var selection: UUID? {
        get { navigation.selection }
        set { navigation.selection = newValue }
    }
    var editor: EditorTarget? {
        get { navigation.editor }
        set { navigation.editor = newValue }
    }
    var scannerOpen: Bool {
        get { navigation.scannerOpen }
        set { navigation.scannerOpen = newValue }
    }
    var pdfPreviewOpen: Bool {
        get { navigation.pdfPreviewOpen }
        set { navigation.pdfPreviewOpen = newValue }
    }
    var pickerPresented: Bool {
        get { navigation.pickerPresented }
        set { navigation.pickerPresented = newValue }
    }
    var deleteCandidate: UUID? {
        get { navigation.deleteCandidate }
        set { navigation.deleteCandidate = newValue }
    }
    var settingsTab: SettingsTab {
        get { navigation.settingsTab }
        set { navigation.settingsTab = newValue }
    }

    init(container: ModelContainer) {
        self.container = container
        self.store = VaultStore(context: container.mainContext)
        self.navigation = VaultNavigation()
        let discovery = HomeDiscoveryService(settings: homeAssistant)
        self.homeAccess = discovery
        discovery.onDiscovered = { [weak self] _ in self?.importDiscovered() }
    }

    @discardableResult
    func addCustomField(named name: String) -> Bool {
        navigation.addCustomField(named: name)
    }

    func removeCustomField(named name: String) {
        navigation.removeCustomField(named: name)
        store.clearCustomField(named: name)
    }

    var context: ModelContext { container.mainContext }

    func pages(homes: [Home]) -> [SidebarItem] {
        navigation.pages(homes: homes)
    }

    func visibleAccessories(_ all: [Accessory], page: SidebarItem) -> [Accessory] {
        navigation.visibleAccessories(all, page: page, rooms: store.allRooms())
    }

    /// Called once at launch; discovered devices become New Devices rows.
    /// A live run finishes after this returns, and the service calls back
    /// into `importDiscovered()` when it does.
    func startHomeDiscovery() {
        homeAccess.start()
        importDiscovered()
    }

    /// Asks Home Assistant for its devices now, from the menu.
    func refreshDiscovery() {
        homeAccess.refresh()
    }

    /// Brings the service's discovered devices into the vault. Home
    /// Assistant has one location, not named homes, so a device with no
    /// home name lands in the vault's only Home, or a Home named "Home"
    /// when the vault has none yet. A room name that does not exist yet is
    /// created under that Home, so a discovered device keeps its room.
    func importDiscovered() {
        guard homeAccess.access == .authorized, !homeAccess.discovered.isEmpty else { return }
        store.importDiscovered(homeAccess.discovered,
                               resolveHome: { name in
                                   if let name {
                                       return allHomes().first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                                           ?? createHome(named: name)
                                   }
                                   let homes = allHomes()
                                   if homes.count == 1 { return homes[0] }
                                   if homes.isEmpty { return createHome(named: "Home") }
                                   return nil
                               },
                               resolveRoom: { home, name in
                                   guard let name else { return nil }
                                   return rooms(in: home).first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                                       ?? createRoom(named: name, in: home)
                               })
    }

    /// What New Devices should show when the list has no rows. After import,
    /// discovered devices are rows in that list, so only the empty states need
    /// the permission and searching messages.
    func newDevicesState(visibleCount: Int) -> NewDevicesViewState {
        let devices = visibleCount == 0 ? [] : homeAccess.discovered
        return NewDevicesViewState.resolve(access: homeAccess.access,
                                           visibleDevices: devices,
                                           isSearching: homeAccess.isSearching)
    }

    // MARK: - Store forwards

    func allHomes() -> [Home] { store.allHomes() }
    func allRooms() -> [Room] { store.allRooms() }
    func allAccessories() -> [Accessory] { store.allAccessories() }
    func accessory(_ uuid: UUID?) -> Accessory? { store.accessory(uuid) }
    func home(_ uuid: UUID?) -> Home? { store.home(uuid) }
    func rooms(in home: Home?) -> [Room] { store.rooms(in: home) }
    func createHome(named name: String) -> Home { store.createHome(named: name) }
    func createRoom(named name: String, in home: Home) -> Room { store.createRoom(named: name, in: home) }
    func backupDocument() -> BackupDocument { store.backupDocument() }

    @discardableResult
    func importBackup(_ document: BackupDocument) -> Int {
        let added = store.importBackup(document)
        importMessage = "Imported \(added) \(added == 1 ? "accessory" : "accessories")."
        return added
    }

    func pageID(_ page: SidebarItem) -> String {
        if case .home(let uuid) = page {
            navigation.pageID(page, homeName: home(uuid)?.name)
        } else {
            navigation.pageID(page, homeName: nil)
        }
    }

    /// Copies the canonical code, not the display form, so a phone can pair it.
    @discardableResult
    func copyCode(_ uuid: UUID?) -> Bool {
        guard let code = accessory(uuid)?.code else { return false }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code.value, forType: .string)
        copyFeedback = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1_200))
            if copyFeedback { copyFeedback = false }
        }
        return true
    }

    func requestNew() { navigation.editor = .new }
    func requestEdit(_ uuid: UUID) { navigation.editor = .edit(uuid) }
    func closeEditor() { navigation.editor = nil }

    @discardableResult
    func saveNew(_ draft: AccessoryDraft) -> UUID {
        let uuid = store.saveNew(draft)
        sidebar = .allAccessories
        selection = uuid
        return uuid
    }

    func update(_ uuid: UUID, with draft: AccessoryDraft) {
        store.update(uuid, with: draft)
        selection = uuid
    }

    func requestDelete(_ uuid: UUID) {
        deleteCandidate = uuid
    }

    func delete(_ uuid: UUID, undo: UndoManager? = nil) {
        guard let backup = store.delete(uuid) else { return }
        let remaining = allAccessories()
        deleteCandidate = nil
        if selection == uuid {
            selection = remaining.first { $0.uuid != uuid }?.uuid
        }
        let manager = undo ?? undoManager ?? NSApp.undoManager
        manager?.registerUndo(withTarget: self) { model in model.restore(backup) }
        manager?.setActionName("Delete Accessory")
    }

    /// Puts a deleted accessory back and selects it.
    func restore(_ backup: AccessoryBackup) {
        store.restore(backup)
        selection = backup.uuid
    }
}
