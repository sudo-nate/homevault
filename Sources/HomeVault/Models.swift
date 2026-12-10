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

/// App-wide state shared by views, toolbar, and menu commands.
@Observable
@MainActor
final class AppModel {
    let container: ModelContainer

    var sidebar: SidebarItem? = .allAccessories
    var filter: AccessoryFilter = .all
    var searchText = ""
    var copyFeedback = false
    /// Names defined in Settings; values live on each Accessory's customFields.
    var customFieldNames: [String] = AppModel.readCustomFieldNames() {
        didSet { if !Store.isOverridden { UserDefaults.standard.set(customFieldNames, forKey: "customFields") } }
    }
    var importMessage: String?
    var importMessagePresented: Bool {
        get { importMessage != nil }
        set { if !newValue { importMessage = nil } }
    }
    /// `uuid`, not `persistentModelID`: the latter changes on the first save.
    var selection: UUID? {
        didSet { MenuState.shared.update(selection) }
    }
    var editor: EditorTarget?
    var pickerPresented = false
    var deleteCandidate: UUID?
    /// The window's undo manager, supplied by ContentView, so Cmd+Z reverses a delete.
    var undoManager: UndoManager?

    var settingsTab: SettingsTab = SettingsTab(
        rawValue: UserDefaults.standard.string(forKey: "settings.tab") ?? ""
    ) ?? .general {
        didSet { if !Store.isOverridden { UserDefaults.standard.set(settingsTab.rawValue, forKey: "settings.tab") } }
    }

    init(container: ModelContainer) {
        self.container = container
    }

    private static func readCustomFieldNames() -> [String] {
        UserDefaults.standard.stringArray(forKey: "customFields") ?? []
    }

    @discardableResult
    func addCustomField(named name: String) -> Bool {
        let clean = ItemTitle.clean(name)
        guard clean != "New Item", !customFieldNames.contains(clean) else { return false }
        customFieldNames.append(clean)
        return true
    }

    func removeCustomField(named name: String) {
        customFieldNames.removeAll { $0 == name }
        for accessory in allAccessories() where accessory.customFields[name] != nil {
            accessory.customFields[name] = nil
        }
        try? context.save()
    }

    var context: ModelContext { container.mainContext }

    /// Fixed pages first, then the person's Homes. Snapshot mode walks this.
    func pages(homes: [Home]) -> [SidebarItem] {
        [.newDevices, .allAccessories] + homes.map { .home($0.uuid) }
    }

    /// The single filter applied wherever accessories are listed. Kept here so
    /// the list, the Filter menu, search, and the self-test see the same result.
    func visibleAccessories(_ all: [Accessory], page: SidebarItem) -> [Accessory] {
        let scoped: [Accessory]
        switch page {
        case .newDevices:
            scoped = all.filter { SetupCodeParser.parse($0.setupCode) == nil }
        case .allAccessories:
            scoped = all
        case .home(let uuid):
            scoped = all.filter { $0.homeUUID == uuid }
        }
        let byHome: [Accessory]
        switch filter {
        case .all: byHome = scoped
        case .inAppleHome: byHome = scoped.filter(\.inAppleHome)
        case .notInAppleHome: byHome = scoped.filter { !$0.inAppleHome }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return byHome }
        let roomNames = Dictionary(uniqueKeysWithValues: allRooms().map { (Optional($0.uuid), $0.name) })
        return byHome.filter { accessory in
            [accessory.name, accessory.manufacturer, accessory.model, roomNames[accessory.roomUUID] ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    func allRooms() -> [Room] {
        (try? context.fetch(FetchDescriptor<Room>())) ?? []
    }

    /// A snapshot of the whole vault in the export format.
    func backupDocument() -> BackupDocument {
        BackupDocument(
            exportedAt: Date.now,
            homes: allHomes().map { .init(uuid: $0.uuid, name: $0.name) },
            rooms: allRooms().map { .init(uuid: $0.uuid, name: $0.name, homeUUID: $0.homeUUID) },
            accessories: allAccessories().map { accessory in
                .init(uuid: accessory.uuid, name: accessory.name, createdAt: accessory.createdAt,
                      homeUUID: accessory.homeUUID, roomUUID: accessory.roomUUID,
                      category: accessory.category, protocolRaw: accessory.protocolRaw,
                      inAppleHome: accessory.inAppleHome, setupCode: accessory.setupCode,
                      manufacturer: accessory.manufacturer, model: accessory.model,
                      serialNumber: accessory.serialNumber, notes: accessory.notes,
                      customFields: accessory.customFields)
            }
        )
    }

    /// A file-safe name for a snapshot of one page, including each Home.
    func pageID(_ page: SidebarItem) -> String {
        switch page {
        case .home(let uuid):
            let name = home(uuid)?.name.lowercased() ?? "home"
            return "home-" + name.replacingOccurrences(of: " ", with: "-")
        default:
            return page.id
        }
    }

    func allHomes() -> [Home] {
        (try? context.fetch(FetchDescriptor<Home>(sortBy: [SortDescriptor(\.name)]))) ?? []
    }

    func allAccessories() -> [Accessory] {
        (try? context.fetch(FetchDescriptor<Accessory>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
    }

    func accessory(_ uuid: UUID?) -> Accessory? {
        guard let uuid else { return nil }
        let predicate = #Predicate<Accessory> { $0.uuid == uuid }
        return try? context.fetch(FetchDescriptor(predicate: predicate)).first
    }

    func home(_ uuid: UUID?) -> Home? {
        guard let uuid else { return nil }
        let predicate = #Predicate<Home> { $0.uuid == uuid }
        return try? context.fetch(FetchDescriptor(predicate: predicate)).first
    }

    func rooms(in home: Home?) -> [Room] {
        guard let homeUUID = home?.uuid else { return [] }
        let predicate = #Predicate<Room> { $0.homeUUID == homeUUID }
        return (try? context.fetch(FetchDescriptor(predicate: predicate))) ?? []
    }

    func createHome(named name: String) -> Home {
        let home = Home(name: ItemTitle.clean(name))
        context.insert(home)
        try? context.save()
        return home
    }

    func createRoom(named name: String, in home: Home) -> Room {
        let room = Room(name: ItemTitle.clean(name), homeUUID: home.uuid)
        context.insert(room)
        try? context.save()
        return room
    }

    /// Restores only records whose stable uuid is not in the store yet.
    @discardableResult
    func importBackup(_ document: BackupDocument) -> Int {
        var homeIDs = Set(allHomes().map(\.uuid))
        var roomIDs = Set(allRooms().map(\.uuid))
        var accessoryIDs = Set(allAccessories().map(\.uuid))

        for record in BackupImporter.missingHomes(in: document, existingUUIDs: homeIDs) {
            let home = Home(name: record.name)
            home.uuid = record.uuid
            context.insert(home)
            homeIDs.insert(record.uuid)
        }
        for record in BackupImporter.missingRooms(in: document, existingUUIDs: roomIDs) {
            let room = Room(name: record.name, homeUUID: record.homeUUID)
            room.uuid = record.uuid
            context.insert(room)
            roomIDs.insert(record.uuid)
        }
        let added = BackupImporter.missingAccessories(in: document, existingUUIDs: accessoryIDs)
        for record in added {
            let accessory = Accessory(name: record.name)
            accessory.uuid = record.uuid
            accessory.createdAt = record.createdAt
            accessory.homeUUID = record.homeUUID
            accessory.roomUUID = record.roomUUID
            accessory.category = record.category
            accessory.protocolRaw = record.protocolRaw
            accessory.inAppleHome = record.inAppleHome
            accessory.setupCode = record.setupCode
            accessory.manufacturer = record.manufacturer
            accessory.model = record.model
            accessory.serialNumber = record.serialNumber
            accessory.notes = record.notes
            accessory.customFields = record.customFields
            context.insert(accessory)
            accessoryIDs.insert(record.uuid)
        }
        try? context.save()
        importMessage = "Imported \(added.count) \(added.count == 1 ? "accessory" : "accessories")."
        return added.count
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

    func requestNew() {
        editor = .new
    }

    func requestEdit(_ uuid: UUID) {
        editor = .edit(uuid)
    }

    func closeEditor() {
        editor = nil
    }

    @discardableResult
    func saveNew(_ draft: AccessoryDraft) -> UUID {
        let accessory = Accessory(name: ItemTitle.clean(draft.name))
        apply(draft, to: accessory)
        context.insert(accessory)
        try? context.save()
        sidebar = .allAccessories
        selection = accessory.uuid
        return accessory.uuid
    }

    func update(_ uuid: UUID, with draft: AccessoryDraft) {
        guard let accessory = accessory(uuid) else { return }
        accessory.name = ItemTitle.clean(draft.name)
        apply(draft, to: accessory)
        try? context.save()
        selection = uuid
    }

    func requestDelete(_ uuid: UUID) {
        deleteCandidate = uuid
    }

    func delete(_ uuid: UUID, undo: UndoManager? = nil) {
        guard let accessory = accessory(uuid) else { return }
        let backup = AccessoryBackup(accessory)
        let remaining = allAccessories()
        context.delete(accessory)
        try? context.save()
        deleteCandidate = nil
        if selection == uuid {
            selection = remaining.first { $0.uuid != uuid }?.uuid
        }
        let manager = undo ?? undoManager ?? NSApp.undoManager
        manager?.registerUndo(withTarget: self) { model in model.restore(backup) }
        manager?.setActionName("Delete Accessory")
    }

    /// Puts a deleted accessory back with its original id and metadata.
    func restore(_ backup: AccessoryBackup) {
        let accessory = Accessory(name: backup.name)
        accessory.uuid = backup.uuid
        accessory.createdAt = backup.createdAt
        accessory.homeUUID = backup.homeUUID
        accessory.roomUUID = backup.roomUUID
        accessory.category = backup.category
        accessory.protocolRaw = backup.protocolRaw
        accessory.inAppleHome = backup.inAppleHome
        accessory.setupCode = backup.setupCode
        accessory.manufacturer = backup.manufacturer
        accessory.model = backup.model
        accessory.serialNumber = backup.serialNumber
        accessory.notes = backup.notes
        accessory.customFields = backup.customFields
        context.insert(accessory)
        try? context.save()
        selection = accessory.uuid
    }

    private func apply(_ draft: AccessoryDraft, to accessory: Accessory) {
        accessory.homeUUID = draft.homeUUID
        accessory.roomUUID = draft.roomUUID
        accessory.category = draft.category.rawValue
        accessory.protocolRaw = draft.pairingProtocol.rawValue
        accessory.inAppleHome = draft.inAppleHome
        accessory.setupCode = SetupCodeParser.parse(draft.setupCode)?.value ?? draft.setupCode
        accessory.manufacturer = draft.manufacturer
        accessory.model = draft.model
        accessory.serialNumber = draft.serialNumber
        accessory.notes = draft.notes
        accessory.customFields = draft.customFields
    }
}
