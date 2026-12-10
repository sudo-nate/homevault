import HomeVaultKit
import SwiftUI

/// The right column. Keeps the QR plaque big enough to scan and the metadata
/// close to it, while the list stays usable beside it.
struct AccessoryDetail: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let accessory = model.accessory(model.selection) {
            detail(accessory)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Edit…") { model.requestEdit(accessory.uuid) }
                            .help("Edit this accessory")
                    }
                }
        } else {
            VStack(spacing: Space.md) {
                Image(systemName: "house.fill")
                    .font(.system(size: 108))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func detail(_ accessory: Accessory) -> some View {
        let home = model.home(accessory.homeUUID)
        let room = model.rooms(in: home).first { $0.uuid == accessory.roomUUID }
        return ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                heading(accessory, home: home?.name, room: room?.name)
                    .gridProbe("detail-heading", area: "detail")

                SetupCodePlaque(code: accessory.setupCode)
                    .frame(maxWidth: .infinity)
                    .gridProbe("detail-plaque", area: "detail")

                HStack(spacing: Space.sm) {
                    Button { model.copyCode(accessory.uuid) } label: {
                        Label(accessory.code?.value ?? "No Setup Code", systemImage: "doc.on.doc")
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy Setup Code (Command-C)")
                    .disabled(accessory.code == nil)
                    if model.copyFeedback {
                        Text("Copied")
                            .font(.caption)
                            .foregroundStyle(Palette.accentText)
                            .accessibilityIdentifier("copied-feedback")
                    }
                }
                .gridProbe("detail-code", area: "detail")

                metadata(accessory, home: home?.name, room: room?.name)
                    .gridProbe("detail-metadata", area: "detail")

                if !model.customFieldNames.isEmpty {
                    Section("Custom Fields") {
                        ForEach(model.customFieldNames, id: \.self) { name in
                            if let value = accessory.customFields[name], !value.isEmpty {
                                LabeledContent(name, value: value)
                            }
                        }
                    }
                    .formStyle(.grouped)
                }

                if !accessory.notes.isEmpty {
                    Section("Notes") {
                        Text(accessory.notes)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(Space.margin)
            .gridArea("detail")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(accessory.name)
    }

    private func heading(_ accessory: Accessory, home: String?, room: String?) -> some View {
        HStack(alignment: .center, spacing: Space.md) {
            Image(systemName: accessory.categoryValue.symbol)
                .font(.system(size: 28))
                .foregroundStyle(Palette.accentText)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(accessory.name)
                    .font(.title3.weight(.semibold))
                Text([home, room].compactMap { $0 }.joined(separator: "  ›  "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func metadata(_ accessory: Accessory, home: String?, room: String?) -> some View {
        Form {
            LabeledContent("Category", value: accessory.categoryValue.rawValue)
            LabeledContent("Protocol", value: accessory.protocolRaw)
            LabeledContent("Home", value: home ?? "—")
            LabeledContent("Room", value: room ?? "—")
            LabeledContent("In Apple Home", value: accessory.inAppleHome ? "Yes" : "No")
            LabeledContent("Manufacturer", value: accessory.manufacturer)
            LabeledContent("Model", value: accessory.model)
            LabeledContent("Serial Number", value: accessory.serialNumber)
        }
        .formStyle(.grouped)
        .disabled(true)
    }
}
