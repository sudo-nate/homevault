import AppKit
import HomeVaultKit
import IOKit.pwr_mgt
import SwiftUI

/// Screenshot mode for agents.
///   APP_STORE=/tmp/test.store APP_SNAPSHOT=/tmp/shots ~/Applications/HomeVault.app/Contents/MacOS/HomeVault
/// writes <page>-light.png and <page>-dark.png for every sidebar page, and
/// settings-<tab>-light.png and settings-<tab>-dark.png for every Settings tab,
/// plus editor-new and editor-edit sheets, then quits.
/// Each PNG gets a <page>-<mode>-layout.json with the grid probes.
/// APP_SNAPSHOT_PAGES=newDevices,allAccessories,home,editor-new,editor-edit,settings
/// limits what is captured.
enum Snapshot {
    static func runIfRequested(model: AppModel, openSettings: OpenSettingsAction) {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["APP_SNAPSHOT"], !dir.isEmpty else { return }
        guard Store.isOverridden else {
            print("SNAPSHOT refused: set APP_STORE to a file in /tmp")
            NSApp.terminate(nil)
            return
        }
        let only = env["APP_SNAPSHOT_PAGES"].map { Set($0.split(separator: ",").map(String.init)) }
        Task {
            // A sleeping display gives screencapture nothing. Declaring user
            // activity wakes it; the assertion keeps it on until the run quits.
            var activity: IOPMAssertionID = 0
            IOPMAssertionDeclareUserActivity("Snapshots" as CFString, kIOPMUserActiveLocal, &activity)
            var awake: IOPMAssertionID = 0
            IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                        IOPMAssertionLevel(kIOPMAssertionLevelOn), "Snapshots" as CFString, &awake)
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try? await Task.sleep(for: .seconds(1.5))

            let pages = model.pages(homes: model.allHomes())
            for mode in ["light", "dark"] {
                NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                for page in pages where only?.contains(page.id) ?? true {
                    model.sidebar = page
                    model.selection = nil
                    try? await Task.sleep(for: .seconds(0.8))
                    capture(to: "\(dir)/\(model.pageID(page))-\(mode).png")
                }
            }

            // A selected accessory shows the QR plaque and metadata. The page
            // captures above keep the empty-state watermark for comparison.
            if only == nil || only?.contains("detail") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.sidebar = .allAccessories
                    model.selection = model.allAccessories()
                        .first(where: { !$0.customFields.isEmpty && SetupCodeParser.parse($0.setupCode) != nil })?
                        .uuid ?? model.allAccessories().first(where: { SetupCodeParser.parse($0.setupCode) != nil })?.uuid
                    try? await Task.sleep(for: .seconds(0.8))
                    capture(to: "\(dir)/detail-\(mode).png")
                    model.copyFeedback = true
                    try? await Task.sleep(for: .seconds(0.4))
                    capture(to: "\(dir)/copy-\(mode).png")
                    model.copyFeedback = false
                }
            }

            if only == nil || only?.contains("pdfPreview") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.pdfPreviewOpen = true
                    try? await Task.sleep(for: .seconds(0.9))
                    capture(to: "\(dir)/pdfPreview-\(mode).png", window: sheetWindow())
                    model.pdfPreviewOpen = false
                    try? await Task.sleep(for: .seconds(0.4))
                }
            }

            if only == nil || only?.contains("homeAccess") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.sidebar = .newDevices
                    model.homeAccess.setTestState(
                        access: .denied,
                        reason: "Add your Home Assistant host and token in Settings to discover devices.")
                    // A search with no matches forces the empty state, where
                    // the permission message belongs.
                    model.searchText = "no-such-device"
                    try? await Task.sleep(for: .seconds(0.8))
                    capture(to: "\(dir)/homeAccess-\(mode).png")
                    model.searchText = ""
                    model.homeAccess.setTestState(access: .authorized)
                }
            }

            if only == nil || only?.contains("search") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.sidebar = .allAccessories
                    model.searchText = "light"
                    try? await Task.sleep(for: .seconds(0.8))
                    capture(to: "\(dir)/search-\(mode).png")
                    model.searchText = ""
                }
            }

            if only == nil || only?.contains("editor-new") == true || only?.contains("editor-edit") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    if only?.contains("editor-new") ?? true {
                        model.requestNew()
                        try? await Task.sleep(for: .seconds(0.9))
                        capture(to: "\(dir)/editor-new-\(mode).png", window: sheetWindow())
                        model.closeEditor()
                        try? await Task.sleep(for: .seconds(0.5))
                    }
                    if only?.contains("editor-edit") ?? true,
                       let accessory = model.allAccessories().first(where: { SetupCodeParser.parse($0.setupCode) != nil }) {
                        model.sidebar = .allAccessories
                        model.selection = accessory.uuid
                        model.requestEdit(accessory.uuid)
                        try? await Task.sleep(for: .seconds(0.9))
                        capture(to: "\(dir)/editor-edit-\(mode).png", window: sheetWindow())
                        model.closeEditor()
                        try? await Task.sleep(for: .seconds(0.5))
                    }
                }
            }

            if only == nil || only?.contains("scanner") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.sidebar = .allAccessories
                    if let accessory = model.allAccessories().first(where: { SetupCodeParser.parse($0.setupCode) != nil }) {
                        model.selection = accessory.uuid
                        model.requestEdit(accessory.uuid)
                        model.scannerOpen = true
                        try? await Task.sleep(for: .seconds(0.9))
                        capture(to: "\(dir)/scanner-\(mode).png", window: sheetWindow())
                        model.scannerOpen = false
                        model.closeEditor()
                        try? await Task.sleep(for: .seconds(0.4))
                    }
                }
            }

            if only == nil || only?.contains("picker") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    model.sidebar = .newDevices
                    model.pickerPresented = true
                    try? await Task.sleep(for: .seconds(0.9))
                    capture(to: "\(dir)/picker-\(mode).png", window: sheetWindow())
                    model.pickerPresented = false
                    try? await Task.sleep(for: .seconds(0.5))
                }
            }

            if only == nil || only?.contains("about") == true {
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    NSApp.orderFrontStandardAboutPanel()
                    try? await Task.sleep(for: .seconds(0.8))
                    // The standard About panel has an empty title, so find it
                    // as the visible window that is not the main one.
                    let main = NSApp.windows.first { $0.canBecomeMain && !$0.isSheet }
                    let about = NSApp.windows.first { $0 !== main && $0.isVisible && !$0.isSheet }
                    capture(to: "\(dir)/about-\(mode).png", window: about)
                    about?.close()
                    try? await Task.sleep(for: .seconds(0.3))
                }
            }

            if only == nil || only?.contains("settings") == true {
                let main = NSApp.windows.first { $0.canBecomeMain && !$0.isSheet }
                openSettings()
                try? await Task.sleep(for: .seconds(1))
                for mode in ["light", "dark"] {
                    NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
                    for tab in SettingsTab.allCases {
                        model.settingsTab = tab
                        try? await Task.sleep(for: .seconds(0.8))
                        let settings = NSApp.windows.first { $0.isVisible && $0 !== main && !$0.isSheet }
                        capture(to: "\(dir)/settings-\(tab.rawValue)-\(mode).png", window: settings)
                    }
                }
            }
            print("SNAPSHOT done \(dir)")
            // An open sheet refuses terminate, and the run would wait forever.
            for window in NSApp.windows { if let sheet = window.attachedSheet { window.endSheet(sheet) } }
            NSApp.terminate(nil)
        }
    }

    private static func sheetWindow() -> NSWindow? {
        NSApp.windows.first { $0.isSheet && $0.isVisible }
    }

    /// Captures the real window with screencapture, so glass, sidebars, and
    /// materials look exactly as on screen. That needs Screen Recording
    /// permission for the app that started this one (your terminal, or Claude).
    /// Without it, falls back to drawing the view hierarchy, which leaves
    /// sidebars and glass blank.
    private static func capture(to path: String, window: NSWindow? = nil) {
        // Another app can hide this one while snapshots run (computer use hides
        // apps it does not control). Hidden windows cannot be captured.
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        guard let window = window ?? NSApp.windows.first(where: { $0.canBecomeMain && !$0.isSheet }) else {
            print("SNAPSHOT no window")
            return
        }
        // Active, like a window someone is using: real accent colors and focus rings.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        let size = window.contentView?.bounds.size ?? .zero
        GridProbes.shared.write(to: path.replacingOccurrences(of: ".png", with: "-layout.json"), window: size)
        try? FileManager.default.removeItem(atPath: path)
        // The first capture of a run sometimes misses the window. Try three times.
        for _ in 1...3 {
            let shot = Process()
            shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            shot.arguments = ["-x", "-o", "-l", String(window.windowNumber), path]
            try? shot.run()
            shot.waitUntilExit()
            if FileManager.default.fileExists(atPath: path) {
                print("SNAPSHOT \(path)")
                return
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        guard let view = window.contentView?.superview ?? window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
            print("SNAPSHOT \(path) (fallback: no Screen Recording permission, sidebars and glass are blank)")
        }
    }
}
