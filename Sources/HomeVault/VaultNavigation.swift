import HomeVaultKit
import SwiftUI

/// Transient session state: where the person is, what is selected, which
/// sheets and dialogs are open, and what the toolbar shows. Nothing here is
/// saved to the document store, so changing it never writes data.
@Observable
@MainActor
final class VaultNavigation {
    var sidebar: SidebarItem? = .allAccessories
    var filter: AccessoryFilter = .all
    var searchText = ""
    var copyFeedback = false

    /// Names defined in Settings; values live on each Accessory's customFields.
    var customFieldNames: [String] = VaultNavigation.readCustomFieldNames() {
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
    var scannerOpen = false
    var pdfPreviewOpen = false
    var pickerPresented = false
    var deleteCandidate: UUID?

    var settingsTab: SettingsTab = SettingsTab(
        rawValue: UserDefaults.standard.string(forKey: "settings.tab") ?? ""
    ) ?? .general {
        didSet { if !Store.isOverridden { UserDefaults.standard.set(settingsTab.rawValue, forKey: "settings.tab") } }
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
    }

    /// Fixed pages first, then the person's Homes. Snapshot mode walks this.
    func pages(homes: [Home]) -> [SidebarItem] {
        [.newDevices, .allAccessories] + homes.map { .home($0.uuid) }
    }

    /// The single filter applied wherever accessories are listed. Kept here so
    /// the list, the Filter menu, search, and the self-test see the same result.
    func visibleAccessories(_ all: [Accessory], page: SidebarItem, rooms: [Room]) -> [Accessory] {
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
        let roomNames = Dictionary(uniqueKeysWithValues: rooms.map { (Optional($0.uuid), $0.name) })
        return byHome.filter { accessory in
            [accessory.name, accessory.manufacturer, accessory.model, roomNames[accessory.roomUUID] ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    /// A file-safe name for a snapshot of one page, including each Home.
    func pageID(_ page: SidebarItem, homeName: String?) -> String {
        switch page {
        case .home:
            "home-" + (homeName ?? "home").lowercased().replacingOccurrences(of: " ", with: "-")
        default:
            page.id
        }
    }
}
