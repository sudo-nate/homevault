import HomeVaultKit
import SwiftData
import SwiftUI

/// One sheet for both New Accessory and Editing <Name>. Cancel never touches
/// the store: all edits live in a value draft until Save.
struct AccessoryEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Query private var accessories: [Accessory]
    @Query private var homes: [Home]
    @FocusState private var focus: Field?

    let target: EditorTarget

    @State private var draft = AccessoryDraft()
    @State private var populated = false
    @State private var showingCode = false
    @State private var showingNewHome = false
    @State private var showingNewRoom = false
    @State private var newHomeName = ""
    @State private var newRoomName = ""

    private enum Field: Hashable { case name, code }

    private var existing: Accessory? {
        if case .edit(let uuid) = target { return accessories.first { $0.uuid == uuid } }
        return nil
    }

    private var title: String {
        existing.map { "Editing \($0.name)" } ?? "New Accessory"
    }

    private var nameIsValid: Bool {
        !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var codeIsValid: Bool { SetupCodeParser.parse(draft.setupCode) != nil }
    private var canSave: Bool { nameIsValid && codeIsValid }

    private var selectedHome: Home? { homes.first { $0.uuid == draft.homeUUID } }
    private var availableRooms: [Room] { model.rooms(in: selectedHome) }

    var body: some View {
        Group {
            if model.scannerOpen {
                ScanCodeView { code in
                    draft.setupCode = code
                    showingCode = true
                    model.scannerOpen = false
                } onCancel: {
                    model.scannerOpen = false
                }
            } else {
                editorContent
            }
        }
        .gridArea("editor")
        .frame(width: 560, height: model.scannerOpen ? 480 : 640)
        // A new accessory focuses its Name field; an edit opens calm, with
        // no focus ring on Cancel. The scanner owns its own focus behavior.
        .modifier(CalmSheet(calm: existing != nil && !model.scannerOpen))
        .task {
            guard !populated else { return }
            if let existing { draft = AccessoryDraft.from(existing) }
            showingCode = existing == nil || !codeIsValid
            populated = true
            if existing == nil { focus = .name }
        }
        .alert("New Home", isPresented: $showingNewHome) {
            TextField("Home name", text: $newHomeName)
            Button("Cancel", role: .cancel) { newHomeName = "" }
            Button("Create") {
                let home = model.createHome(named: newHomeName)
                draft.homeUUID = home.uuid
                draft.roomUUID = nil
                newHomeName = ""
            }
        } message: {
            Text("Add a Home to organize accessories by location.")
        }
        .alert("New Room", isPresented: $showingNewRoom) {
            TextField("Room name", text: $newRoomName)
            Button("Cancel", role: .cancel) { newRoomName = "" }
            Button("Create") {
                guard let home = selectedHome else { return }
                let room = model.createRoom(named: newRoomName, in: home)
                draft.roomUUID = room.uuid
                newRoomName = ""
            }
        } message: {
            Text("Add a Room inside the selected Home.")
        }
    }

    private var editorContent: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: Space.lg) {
                    SetupCodePlaque(code: draft.setupCode)
                        .frame(maxWidth: .infinity)
                    HStack(spacing: Space.lg) {
                        Button("Change Code") { showingCode.toggle(); focus = .code }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.accentText)
                        Button("Scan with Camera") { model.scannerOpen = true }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.accentText)
                    }
                    if showingCode || !codeIsValid { codeEntry }
                    fields
                }
                .padding(Space.md)
            }
        }
    }

    private struct CalmSheet: ViewModifier {
        let calm: Bool
        func body(content: Content) -> some View {
            if calm { content.noInitialFocus() } else { content }
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Spacer()
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Save") { save() }
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
    }

    private var codeEntry: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            TextField("XXXX-XXXX or MT:...", text: $draft.setupCode)
                .font(.system(.body, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .focused($focus, equals: .code)
                .onSubmit { if canSave { save() } }
                .accessibilityLabel("Setup Code")
            if !draft.setupCode.isEmpty && !codeIsValid {
                Text(SetupCodeParser.invalidMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("setup-code-error")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var fields: some View {
        Form {
            Section("Accessory") {
                TextField("Name", text: $draft.name)
                    .focused($focus, equals: .name)
                    .onSubmit { if canSave { save() } }
                Picker("Home", selection: $draft.homeUUID) {
                    Text("Select a Home").tag(nil as UUID?)
                    ForEach(homes) { Text($0.name).tag(Optional($0.uuid)) }
                    Divider()
                    Button("New Home…") { showingNewHome = true }
                }
                Picker("Room", selection: $draft.roomUUID) {
                    Text(availableRooms.isEmpty ? "No Rooms Found" : "No Room").tag(nil as UUID?)
                    ForEach(availableRooms) { Text($0.name).tag(Optional($0.uuid)) }
                    if selectedHome != nil {
                        Divider()
                        Button("New Room…") { showingNewRoom = true }
                    }
                }
                Picker("Category", selection: $draft.category) {
                    ForEach(AccessoryCategory.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("Protocol", selection: $draft.pairingProtocol) {
                    ForEach(PairingProtocol.allCases) { Text($0.rawValue).tag($0) }
                }
                Toggle("In Apple Home", isOn: $draft.inAppleHome)
            }
            .onChange(of: draft.homeUUID) { _, _ in
                if let room = draft.roomUUID, !availableRooms.contains(where: { $0.uuid == room }) {
                    draft.roomUUID = nil
                }
            }

            Section("Details") {
                TextField("Manufacturer", text: $draft.manufacturer)
                TextField("Model", text: $draft.model)
                TextField("Serial Number", text: $draft.serialNumber)
                TextField("Notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...6)
            }

            if !model.customFieldNames.isEmpty {
                Section("Custom Fields") {
                    ForEach(model.customFieldNames, id: \.self) { name in
                        TextField(name, text: customBinding(name))
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func customBinding(_ name: String) -> Binding<String> {
        Binding(
            get: { draft.customFields[name] ?? "" },
            set: { draft.customFields[name] = $0 }
        )
    }

    private func save() {
        guard canSave else { return }
        if case .edit(let uuid) = target {
            model.update(uuid, with: draft)
        } else {
            model.saveNew(draft)
        }
        dismiss()
    }
}
