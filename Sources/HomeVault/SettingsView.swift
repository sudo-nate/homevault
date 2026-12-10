import SwiftUI

/// The Settings window (Command-Comma). One tab per topic, at most about
/// six. Each tab is a grouped Form that sizes to its content, so the
/// window grows to fit and shows no scroll bar it does not need.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.settingsTab) {
            ForEach(SettingsTab.allCases) { tab in
                page(tab)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .noInitialFocus()
    }

    @ViewBuilder
    private func page(_ tab: SettingsTab) -> some View {
        Form {
            switch tab {
            case .general: GeneralSettings()
            case .appearance: AppearanceSettings()
            case .customFields: CustomFieldsSettings()
            case .dataExport: DataExportSettings()
            }
        }
        .formStyle(.grouped)
        .fitsContent()
        .frame(width: 400)
    }
}

/// The Settings tabs. Snapshot mode walks through every case.
enum SettingsTab: String, CaseIterable, Identifiable {
    case general, appearance, customFields, dataExport

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .customFields: "Custom Fields"
        case .dataExport: "Data Export"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .customFields: "square.and.pencil"
        case .dataExport: "square.and.arrow.up"
        }
    }
}

/// Settings > Custom Fields: define the names; values go on each accessory.
struct CustomFieldsSettings: View {
    @Environment(AppModel.self) private var model
    @State private var newName = ""

    var body: some View {
        Section("Fields") {
            if model.customFieldNames.isEmpty {
                Text("No custom fields yet. Add one below.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.customFieldNames, id: \.self) { name in
                    HStack {
                        Text(name)
                        Spacer()
                        Button("Remove", systemImage: "trash") {
                            model.removeCustomField(named: name)
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.red)
                    }
                }
            }
            HStack {
                TextField("Field name", text: $newName)
                    .onSubmit(add)
                Button("Add") { add() }
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func add() {
        if model.addCustomField(named: newName) { newName = "" }
    }
}

/// Settings > Data Export. Both actions call the same functions as the File
/// menu, and nothing is paywalled or uploaded.
struct DataExportSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("Backup") {
            Button("Export As…", systemImage: "square.and.arrow.up") {
                BackupPanels.export(model: model)
            }
            Button("Import Backup…", systemImage: "square.and.arrow.down") {
                BackupPanels.importBackup(model: model)
            }
            Button("Print QR Sheet…", systemImage: "printer") {
                model.pdfPreviewOpen = true
            }
        }
        Section {
            Text("Backups include all Homes, Rooms, Setup Codes, and Custom Fields. HomeVault stays offline; nothing is uploaded.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage("confirmDelete") private var confirmDelete = true

    var body: some View {
        Section("Accessories") {
            Toggle("Ask before deleting accessories", isOn: $confirmDelete)
        }
        Section("Home Access") {
            LabeledContent("Status", value: homeAccessTitle)
            if let reason = model.homeAccess.unavailableReason {
                Text(reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Link("Open Home Access Settings",
                 destination: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_HomeKit")!)
        }
    }

    private var homeAccessTitle: String {
        switch model.homeAccess.access {
        case .notDetermined: "Not Requested"
        case .searching: "Searching"
        case .authorized: "Enabled"
        case .denied: "Disabled"
        }
    }
}
