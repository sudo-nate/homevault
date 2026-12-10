import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @Environment(\.undoManager) private var undoManager
    @Query private var accessories: [Accessory]

    private var deleteName: String {
        model.accessory(model.deleteCandidate)?.name ?? "this accessory"
    }

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            Sidebar()
        } content: {
            AccessoryList(page: model.sidebar ?? .allAccessories)
                .navigationSplitViewColumnWidth(min: 280, ideal: 340)
        } detail: {
            AccessoryDetail()
        }
        .task {
            let appModel = model
            AppKeyMonitor.shared.onCopy = { [weak appModel] in
                guard let appModel else { return false }
                return appModel.copyCode(appModel.selection)
            }
            AppKeyMonitor.shared.install()
            appModel.undoManager = undoManager
            appModel.startHomeDiscovery()
            SeedData.insertIfRequested(into: appModel)
            SelfTest.runIfRequested(model: appModel)
            Snapshot.runIfRequested(model: appModel, openSettings: openSettings)
        }
        .sheet(item: $model.editor) { target in
            AccessoryEditor(target: target)
        }
        .sheet(isPresented: $model.pickerPresented) {
            DevicePicker()
        }
        .sheet(isPresented: $model.pdfPreviewOpen) {
            QRPreviewSheet()
        }
        .alert("Backup", isPresented: $model.importMessagePresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.importMessage ?? "")
        }
        .confirmationDialog("Delete \(deleteName)?", isPresented: $model.deletePresented) {
            Button("Delete", role: .destructive) {
                if let uuid = model.deleteCandidate { model.delete(uuid) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the saved Setup Code from HomePass.")
        }
    }
}

private extension AppModel {
    /// The dialog is bound to this, so the confirmation can be dismissed.
    var deletePresented: Bool {
        get { deleteCandidate != nil }
        set { if !newValue { deleteCandidate = nil } }
    }
}
