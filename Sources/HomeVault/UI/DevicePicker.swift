import HomeVaultKit
import SwiftData
import SwiftUI

/// The V1 stand-in for HomeKit discovery: accessories already in the vault
/// that still have no Setup Code. Picking one opens its edit sheet, prefilled.
struct DevicePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Query private var accessories: [Accessory]
    @Query private var homes: [Home]
    @Query private var rooms: [Room]

    private var unlinked: [Accessory] {
        model.visibleAccessories(accessories, page: .newDevices)
    }

    private var groups: [(String, [Accessory])] {
        var result: [(String, [Accessory])] = []
        for accessory in unlinked {
            let room = rooms.first { $0.uuid == accessory.roomUUID }?.name ?? "Unassigned"
            let home = homes.first { $0.uuid == accessory.homeUUID }?.name ?? "No Home"
            let key = "\(home) › \(room)"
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
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Text("Pick a Device")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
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
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)

            List {
                ForEach(groups, id: \.0) { group, items in
                    Section(group) {
                        ForEach(items) { accessory in
                            Button {
                                model.requestEdit(accessory.uuid)
                                dismiss()
                            } label: {
                                Label(accessory.name, systemImage: accessory.categoryValue.symbol)
                            }
                        }
                    }
                }
            }
            .overlay {
                if unlinked.isEmpty {
                    ContentUnavailableView("No Devices to Pick",
                                           systemImage: "square.stack.3d.up",
                                           description: Text("Every accessory already has a Setup Code."))
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button("Manually add a Device") {
                model.requestNew()
                dismiss()
            }
            .controlSize(.large)
            .padding(Space.md)
        }
        .frame(width: 520, height: 560)
        .noInitialFocus()
    }
}
