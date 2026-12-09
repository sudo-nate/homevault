import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        NavigationSplitView {
            sidebar
        } content: {
            AccessoryList(page: model.sidebar ?? .allAccessories)
                .navigationSplitViewColumnWidth(min: 260, ideal: 320)
        } detail: {
            AccessoryDetail()
        }
        .task {
            SeedData.insertIfRequested(into: model)
            SelfTest.runIfRequested(model: model)
            Snapshot.runIfRequested(model: model, openSettings: openSettings)
        }
    }

    private var sidebar: some View {
        @Bindable var model = model
        return List(SidebarItem.allCases, selection: $model.sidebar) { page in
            Label(page.title, systemImage: page.symbol)
                .tag(page)
        }
        .navigationSplitViewColumnWidth(min: 180, ideal: 212)
    }
}

struct AccessoryList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query(sort: \Accessory.createdAt, order: .reverse) private var accessories: [Accessory]
    let page: SidebarItem

    private var visible: [Accessory] {
        page == .appleHome ? accessories.filter(\.inAppleHome) : accessories
    }

    var body: some View {
        @Bindable var model = model
        List(visible, selection: $model.selection) { accessory in
            Label(accessory.name, systemImage: accessory.inAppleHome ? "house.fill" : "square.grid.3x3")
                .tag(accessory.id)
                .contextMenu {
                    Button("Delete", role: .destructive) { context.delete(accessory) }
                }
        }
        .overlay {
            if visible.isEmpty {
                ContentUnavailableView(
                    "No Accessories",
                    systemImage: page.symbol,
                    description: Text("Try adding a HomeKit or Matter device.")
                )
            }
        }
        .navigationTitle(page.title)
        .toolbar {
            ToolbarItem {
                Button("Add Accessory", systemImage: "plus") { model.addAccessory() }
                    .help("Add an accessory (Command-N)")
            }
        }
    }
}

struct AccessoryDetail: View {
    @Environment(AppModel.self) private var model
    @Query private var accessories: [Accessory]

    var body: some View {
        if let accessory = accessories.first(where: { $0.id == model.selection }) {
            @Bindable var accessory = accessory
            Form {
                TextField("Name", text: $accessory.name)
                Toggle("In Apple Home", isOn: $accessory.inAppleHome)
                TextField("Notes", text: $accessory.notes, axis: .vertical)
                    .lineLimit(4...)
            }
            .formStyle(.grouped)
        } else {
            ContentUnavailableView("No Selection", systemImage: "house")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
