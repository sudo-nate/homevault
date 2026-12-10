import AppKit
import HomeVaultKit

/// Standard macOS panels for the File > Export / Import commands. Settings
/// calls the same functions, so there is one place that writes or reads files.
@MainActor
enum BackupPanels {
    static func export(model: AppModel) {
        let panel = NSSavePanel()
        panel.title = "Export HomeVault Backup"
        panel.nameFieldStringValue = "HomeVault-Backup.json"
        panel.allowedContentTypes = [.json]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let document = MainActor.assumeIsolated { model.backupDocument() }
            _ = try? BackupExporter.write(document, to: url)
        }
    }
}
