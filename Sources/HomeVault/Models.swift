import Foundation
import SwiftData
import HomeVaultKit

@Model
final class Accessory {
    var name: String
    var notes: String = ""
    var inAppleHome: Bool = true
    var createdAt: Date = Date.now
    /// A stable id for links, sync, and the agent CLI.
    var uuid: UUID = UUID()

    init(name: String) {
        self.name = name
    }
}

/// The sidebar pages. Snapshot mode walks through every case.
enum SidebarItem: String, CaseIterable, Identifiable {
    case allAccessories, appleHome

    var id: String { rawValue }

    var title: String {
        switch self {
        case .allAccessories: "All Accessories"
        case .appleHome: "In Apple Home"
        }
    }

    var symbol: String {
        switch self {
        case .allAccessories: "square.grid.3x3.fill"
        case .appleHome: "house"
        }
    }
}

/// App-wide state that menus, toolbars, and views share.
@Observable
final class AppModel {
    let container: ModelContainer
    var sidebar: SidebarItem? = .allAccessories
    var selection: PersistentIdentifier?
    /// Settings reopens on the last tab. Test and snapshot runs leave it alone.
    var settingsTab: SettingsTab = SettingsTab(rawValue: UserDefaults.standard.string(forKey: "settings.tab") ?? "") ?? .general {
        didSet { if !Store.isOverridden { UserDefaults.standard.set(settingsTab.rawValue, forKey: "settings.tab") } }
    }

    init(container: ModelContainer) {
        self.container = container
    }

    func addAccessory(name: String = "") {
        let cleaned = ItemTitle.clean(name)
        let finalName = cleaned == "New Item" ? "New Accessory" : cleaned
        let accessory = Accessory(name: finalName)
        if sidebar == .appleHome { accessory.inAppleHome = true }
        container.mainContext.insert(accessory)
        selection = accessory.id
    }
}
