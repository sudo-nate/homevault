import HomeVaultKit
import SwiftData
import SwiftUI

/// The middle column: accessories grouped by room, with a native List so
/// arrow keys and Delete work the way people expect on a Mac.
struct AccessoryList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @ObservedObject private var searchFocus = SearchFocus.shared
    @FocusState private var searchFocused: Bool
    @Query(sort: \Accessory.createdAt, order: .reverse) private var accessories: [Accessory]
    @Query private var homes: [Home]
    @Query private var rooms: [Room]
    let page: SidebarItem

    private var visible: [Accessory] {
        model.visibleAccessories(accessories, page: page)
    }

    private var groups: [(String, [Accessory])] {
        var result: [(String, [Accessory])] = []
        for accessory in visible {
            let room = rooms.first { $0.uuid == accessory.roomUUID }?.name ?? "Unassigned"
            let home = homes.first { $0.uuid == accessory.homeUUID }?.name
            let key = page == .newDevices && home != nil ? "\(home!) › \(room)" : room
            if let index = result.firstIndex(where: { $0.0 == key }) {
                result[index].1.append(accessory)
            } else {
                result.append((key, [accessory]))
            }
        }
        return result
    }

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            ForEach(groups, id: \.0) { room, items in
                Section(room) {
                    ForEach(items) { accessory in
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(accessory.name)
                                if !accessory.model.isEmpty {
                                    Text(accessory.model)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } icon: {
                            Image(systemName: accessory.categoryValue.symbol)
                        }
                        .tag(accessory.uuid)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if page == .newDevices { model.requestEdit(accessory.uuid) }
                        }
                        .contextMenu {
                            Button("Edit…") { model.requestEdit(accessory.uuid) }
                            Button("Delete", role: .destructive) { model.requestDelete(accessory.uuid) }
                        }
                    }
                }
            }
        }
        .overlay {
            if visible.isEmpty { empty }
        }
        .safeAreaInset(edge: .bottom) {
            if page == .newDevices {
                Button("Manually add a Device") { model.requestNew() }
                    .controlSize(.large)
                    .padding(Space.md)
            }
        }
        .navigationTitle(page.title(homes: homes))
        .onChange(of: searchFocus.request) { _, _ in searchFocused = true }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search Accessories", text: $model.searchText)
                        .textFieldStyle(.plain)
                        .frame(width: 160)
                        .focused($searchFocused)
                        .accessibilityLabel("Search accessories")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Filter", selection: $model.filter) {
                        ForEach(AccessoryFilter.allCases) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                }
                .help("Filter accessories by Apple Home status")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Add Accessory", systemImage: "plus") { model.requestNew() }
                    .help("Add an accessory (Command-N)")
            }
        }
        .onDeleteCommand {
            if let uuid = model.selection { model.requestDelete(uuid) }
        }
    }

    @ViewBuilder
    private var empty: some View {
        if page == .newDevices {
            switch model.newDevicesState(visibleCount: visible.count) {
            case .searching:
                ContentUnavailableView {
                    Label("Searching for devices…", systemImage: "hourglass")
                } description: {
                    ProgressView()
                }
            case .permissionRequired:
                ContentUnavailableView {
                    Label("Enable Home Access", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(model.homeAccess.unavailableReason
                         ?? "Allow Home Access to see devices from Apple Home. You can still add accessories offline.")
                } actions: {
                    if model.homeAccess.unavailableReason != nil {
                        Button("Open Settings") { openSettings() }
                    } else {
                        Link("Open Settings", destination: Self.homePrivacyURL)
                    }
                    Button("Add Accessory") { model.requestNew() }
                }
            default:
                standardEmpty
            }
        } else {
            standardEmpty
        }
    }

    private var standardEmpty: some View {
        ContentUnavailableView {
            Label(emptyTitle, systemImage: page.symbol)
        } description: {
            Text("Try adding a HomeKit or Matter device.")
        } actions: {
            Button("Add Accessory") { model.requestNew() }
        }
    }

    private static let homePrivacyURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_HomeKit"
    )!

    private var emptyTitle: String {
        switch page {
        case .newDevices: "No New Devices"
        case .allAccessories: "No Accessories"
        case .home(let uuid):
            "No Devices in \(model.home(uuid)?.name ?? "this Home")"
        }
    }
}
