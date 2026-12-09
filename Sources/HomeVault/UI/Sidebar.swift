import SwiftData
import SwiftUI

/// The left column. The three groups match the reference app: Maintenance,
/// Homes, Devices. New Devices carries a badge of accessories with no code.
struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Query private var homes: [Home]
    @Query private var accessories: [Accessory]

    private var unlinked: Int {
        accessories.filter { $0.setupCode.isEmpty }.count
    }

    var body: some View {
        @Bindable var model = model
        List(selection: $model.sidebar) {
            Section("Maintenance") {
                Label("New Devices", systemImage: SidebarItem.newDevices.symbol)
                    .tag(SidebarItem.newDevices)
                    .badge(unlinked > 0 ? unlinked : 0)
            }
            Section("Homes") {
                ForEach(homes) { home in
                    Label(home.name, systemImage: "building.2")
                        .tag(SidebarItem.home(home.uuid))
                }
            }
            Section("Devices") {
                Label("All Accessories", systemImage: SidebarItem.allAccessories.symbol)
                    .tag(SidebarItem.allAccessories)
            }
        }
        .navigationSplitViewColumnWidth(min: 180, ideal: 212)
    }
}
