import HomeVaultKit
import SwiftData
import SwiftUI

/// A preview of page one before writing the printable PDF. One modal only:
/// this sheet replaces the Settings window until Save or Cancel.
struct QRPreviewSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Query private var accessories: [Accessory]

    private var printable: [Accessory] {
        accessories.filter { SetupCodeParser.parse($0.setupCode) != nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Text("Print QR Sheet")
                    .font(.headline)
                Spacer()
                Button("Save PDF") {
                    BackupPanels.exportPDF(model: model)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)

            if let first = printable.first {
                Image(nsImage: QRExport.pageImage(for: first))
                    .resizable()
                    .scaledToFit()
                    .padding(Space.md)
                Text("Page 1 of \(printable.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, Space.sm)
            } else {
                ContentUnavailableView {
                    Label("No Accessories to Print", systemImage: "square.grid.3x3")
                } description: {
                    Text("Add an accessory with a Setup Code first.")
                }
            }
        }
        .frame(width: 560, height: 720)
        .noInitialFocus()
    }
}
