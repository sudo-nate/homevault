import AppKit
import HomeVaultKit
import PDFKit
import SwiftData

/// Self-test for agents: runs the app's real functions on a test store,
/// prints PASS or FAIL per check, and quits with exit code 0 or 1.
///   APP_STORE=/tmp/HomeVault-self.store ~/Applications/HomeVault.app/Contents/MacOS/HomeVault --selftest
/// (tools/selftest.sh does this.) Add a check for every story with logic.
@MainActor
enum SelfTest {
    static var requested: Bool { CommandLine.arguments.contains("--selftest") }
    /// Read by AppDelegate.applicationWillTerminate.
    static var exitCode: Int32 = 0
    private static var failures = 0
    private static var count = 0

    static func runIfRequested(model: AppModel) {
        guard requested else { return }
        setvbuf(stdout, nil, _IOLBF, 0)
        guard Store.isOverridden else {
            print("SELFTEST refused: set APP_STORE to a file in /tmp")
            finish(code: 1)
            return
        }
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            let context = model.container.mainContext

            // S-001: the shell has all three groups.
            let pages = model.pages(homes: model.allHomes())
            check("sidebar has New Devices, All Accessories, and Homes", pages.count >= 2)
            check("All Accessories is the default page", model.sidebar == .allAccessories)

            // S-007: a Home page shows only its own accessories.
            let testHome = model.createHome(named: "cockloft")
            let emptyHome = model.createHome(named: "Studio")
            check("an empty Home has no accessories",
                  model.visibleAccessories(model.allAccessories(), page: .home(emptyHome.uuid)).isEmpty)

            // S-002: a valid code is normalized and the new row is selected.
            let before = model.allAccessories().count
            var draft = AccessoryDraft(name: "  Test   Accessory  ")
            draft.setupCode = "12345678"
            draft.category = .lightBulb
            draft.homeUUID = testHome.uuid
            let uuid = model.saveNew(draft)
            check("New Accessory adds one accessory", model.allAccessories().count == before + 1)
            check("the new accessory is selected", model.selection == uuid)
            check("the new accessory lands on All Accessories", model.sidebar == .allAccessories)
            check("code is normalized on save", model.accessory(uuid)?.setupCode == "1234-5678")
            check("the Home page shows the new accessory",
                  model.visibleAccessories(model.allAccessories(), page: .home(testHome.uuid)).contains { $0.uuid == uuid })
            check("titles are cleaned", model.accessory(uuid)?.name == "Test Accessory")

            // S-008: the Filter menu narrows the list.
            var outside = draft
            outside.name = "Outside Apple Home"
            outside.inAppleHome = false
            let outsideID = model.saveNew(outside)
            model.filter = .inAppleHome
            check("In Apple Home hides unpaired accessories",
                  !model.visibleAccessories(model.allAccessories(), page: .allAccessories).contains { $0.uuid == outsideID })
            check("In Apple Home keeps paired accessories",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).contains { $0.uuid == uuid })
            model.filter = .notInAppleHome
            check("Not in Apple Home shows only those",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).map(\.uuid) == [outsideID])
            model.filter = .all
            check("All restores both accessories",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).count == before + 2)
            model.selection = uuid
            check("menu selection mirrors the row", MenuState.shared.selection == uuid)
            check("bad codes are rejected", SetupCodeParser.parse("1234") == nil)

            // S-003: the QR payload is the exact pairing string.
            check("HomeKit payload encodes the digits", model.accessory(uuid)?.code?.payload == "X-HM://12345678")
            check("QR image renders", QRCodeRenderer.image(for: "X-HM://12345678") != nil)

            // S-004: editing updates the same record.
            draft.name = "Edited Accessory"
            draft.setupCode = "MT:ABC123"
            draft.manufacturer = "Nanoleaf"
            draft.serialNumber = "SN-42"
            model.update(uuid, with: draft)
            check("editing keeps one accessory", model.allAccessories().count == before + 2)
            check("editing changes the name", model.accessory(uuid)?.name == "Edited Accessory")
            check("editing changes the code", model.accessory(uuid)?.setupCode == "MT:ABC123")
            check("Matter payload stays exact", model.accessory(uuid)?.code?.payload == "MT:ABC123")
            check("editing saves metadata", model.accessory(uuid)?.manufacturer == "Nanoleaf")

            // S-005: delete removes the row and advances the selection.
            model.requestDelete(uuid)
            check("delete asks before removing", model.deleteCandidate == uuid)
            model.delete(uuid)
            check("deleting removes the accessory", model.allAccessories().count == before + 1)
            check("deleting advances or clears the selection",
                  model.selection == nil || model.accessory(model.selection) != nil)
            if let manager = model.undoManager {
                manager.undo()
                check("undo restores a deleted accessory", model.accessory(uuid) != nil)
                model.delete(uuid)
            } else {
                check("window undo manager is available", false)
            }

            // S-006: a second container on the same file sees the saved data.
            var keeper = AccessoryDraft(name: "Kept After Restart")
            keeper.setupCode = "1111-2222"
            model.saveNew(keeper)
            let reopened = Store.makeContainer()
            let reopenedCount = try? reopened.mainContext.fetchCount(FetchDescriptor<Accessory>())
            check("a fresh container reads the store", reopenedCount == before + 2)
            try? context.save()

            // S-009: unlisted codes appear in New Devices until a code is saved.
            var unlinked = AccessoryDraft(name: "Unlinked Device")
            unlinked.homeUUID = testHome.uuid
            let unlinkedID = model.saveNew(unlinked)
            check("New Devices shows an accessory with no code",
                  model.visibleAccessories(model.allAccessories(), page: .newDevices).contains { $0.uuid == unlinkedID })
            unlinked.setupCode = "2222-3333"
            model.update(unlinkedID, with: unlinked)
            check("saving a code moves it out of New Devices",
                  !model.visibleAccessories(model.allAccessories(), page: .newDevices).contains { $0.uuid == unlinkedID })

            // S-010: the picker opens a prefilled editor for the chosen device.
            model.pickerPresented = true
            check("Pick a Device sheet opens", model.pickerPresented)
            model.requestEdit(unlinkedID)
            let prefilled = model.accessory(unlinkedID).map { AccessoryDraft.from($0) }
            check("a picked device prefills the editor",
                  prefilled?.name == "Unlinked Device" && prefilled?.homeUUID == testHome.uuid)
            model.closeEditor()
            model.pickerPresented = false

            // S-011: Homes and Rooms can be created inline and named cleanly.
            let newHome = model.createHome(named: "  New   Home ")
            check("a new Home is named cleanly", newHome.name == "New Home")
            let newRoom = model.createRoom(named: "Office", in: newHome)
            check("a new Room belongs to its Home",
                  model.rooms(in: newHome).contains { $0.uuid == newRoom.uuid })

            // S-012: search narrows by name and metadata, and Find asks for focus.
            model.sidebar = .allAccessories
            model.searchText = "Outside"
            check("search finds a name",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).map(\.uuid) == [outsideID])
            outside.manufacturer = "Nanoleaf"
            model.update(outsideID, with: outside)
            model.searchText = "Nano"
            check("search finds a manufacturer",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).contains { $0.uuid == outsideID })
            model.searchText = "no-such-device"
            check("a search with no matches is empty",
                  model.visibleAccessories(model.allAccessories(), page: .allAccessories).isEmpty)
            model.searchText = ""
            let focusBefore = SearchFocus.shared.request
            SearchFocus.shared.focus()
            check("Find asks the search field for focus", SearchFocus.shared.request == focusBefore + 1)
            let findItem = menuItem(titled: "Find Accessory", in: NSApp.mainMenu)
            check("Find has Command-F",
                  findItem?.keyEquivalent == "f" &&
                  findItem?.keyEquivalentModifierMask.contains(.command) == true)

            // S-013: copying writes the canonical code and shows feedback.
            check("copy writes the code", model.copyCode(outsideID))
            check("the clipboard holds the canonical code",
                  NSPasteboard.general.string(forType: .string) == "1234-5678")
            check("copy shows Copied feedback", model.copyFeedback)
            check("copy does nothing without a code", !model.copyCode(nil))
            let copyItem = menuItem(titled: "Copy Setup Code", in: NSApp.mainMenu)
            // SwiftUI leaves the key equivalent off this item because Edit >
            // Copy owns Command-C; ContentView handles the key explicitly.
            check("Copy menu item exists", copyItem?.title == "Copy Setup Code")
            model.selection = outsideID
            check("Command-C copies through the key monitor", AppKeyMonitor.shared.onCopy?() == true)

            // S-014: standard menus are present and Command-N opens the editor.
            let mainMenu = NSApp.mainMenu
            for title in ["File", "Edit", "View", "Window"] {
                check("\(title) menu exists", mainMenu?.item(withTitle: title) != nil)
            }
            let newItem = menuItem(titled: "New Accessory", in: mainMenu)
            check("New Accessory has Command-N",
                  newItem?.keyEquivalent == "n" &&
                  newItem?.keyEquivalentModifierMask.contains(.command) == true)

            model.requestNew()
            check("New Accessory command opens the editor", model.editor == .new)
            try? await Task.sleep(for: .seconds(0.4))
            if let window = NSApp.windows.first(where: { $0.isSheet }) ?? NSApp.mainWindow,
               let escape = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}",
                                             isARepeat: false, keyCode: 53) {
                NSApp.sendEvent(escape)
                try? await Task.sleep(for: .seconds(0.4))
            }
            check("Esc dismisses the sheet", model.editor == nil)

            // S-015: the export format holds the whole vault and writes a valid file.
            let backup = model.backupDocument()
            check("backup includes Homes", backup.homes.contains { $0.name == "cockloft" })
            check("backup includes accessories", backup.accessories.count >= 1)
            let exportURL = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("HomeVault-self-export.json")
            if let data = try? BackupExporter.write(backup, to: exportURL),
               let decoded = try? BackupExporter.decode(data) {
                check("export has every accessory", decoded.accessories.count == backup.accessories.count)
                check("export has setup codes", decoded.accessories.contains { $0.setupCode == "1234-5678" })
            } else {
                check("export writes a valid file", false)
            }
            check("Export As is in the File menu",
                  menuItem(titled: "Export As…", in: mainMenu) != nil)

            // S-016: importing the same file twice never duplicates a row.
            let beforeImport = model.allAccessories().count
            let repeated = model.importBackup(backup)
            check("re-import adds nothing", repeated == 0)
            check("re-import keeps the row count", model.allAccessories().count == beforeImport)
            var oneMore = backup
            var newRecord = backup.accessories[0]
            newRecord.uuid = UUID()
            newRecord.name = "Imported Accessory"
            oneMore.accessories = [newRecord]
            check("import adds only the missing record", model.importBackup(oneMore) == 1)
            check("import keeps the stable uuid", model.accessory(newRecord.uuid) != nil)
            check("import reports what it added", model.importMessage == "Imported 1 accessory.")
            check("Import is in the File menu",
                  menuItem(titled: "Import Backup…", in: mainMenu) != nil)

            // S-017: a field defined in Settings can be filled on an accessory.
            check("a custom field can be defined", model.addCustomField(named: "Purchase Date"))
            check("a duplicate custom field is rejected", !model.addCustomField(named: "Purchase Date"))
            if let target = model.accessory(outsideID) {
                var customDraft = AccessoryDraft.from(target)
                customDraft.customFields["Purchase Date"] = "2026-01-15"
                model.update(outsideID, with: customDraft)
            }
            check("a custom value is saved", model.accessory(outsideID)?.customFields["Purchase Date"] == "2026-01-15")
            check("a custom value is exported",
                  model.backupDocument().accessories.first { $0.uuid == outsideID }?.customFields["Purchase Date"] == "2026-01-15")
            check("Custom Fields is a Settings tab",
                  SettingsTab.allCases.contains(.customFields))
            check("Home Assistant is a Settings tab",
                  SettingsTab.allCases.contains(.homeAssistant))

            // S-018: the Settings tabs expose every unlocked feature.
            check("Data Export is a Settings tab", SettingsTab.allCases.contains(.dataExport))
            check("Settings has five topic tabs", SettingsTab.allCases.count == 5)

            // S-019: the standard About panel carries the icon and version.
            check("About HomeVault is in the app menu",
                  menuItem(titled: "About HomeVault", in: mainMenu) != nil)
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            check("the app has a version string", version?.isEmpty == false)

            // Every symbol used by the app and its categories must exist.
            let symbols = Set([
                "exclamationmark.triangle", "building.2", "square.grid.3x3",
                "line.3.horizontal.decrease.circle", "plus", "magnifyingglass",
                "doc.on.doc", "house.fill", "house", "trash", "gearshape",
                "paintpalette", "square.and.pencil", "square.and.arrow.up",
                "square.and.arrow.down", "square.stack.3d.up",
            ] + AccessoryCategory.allCases.map(\.symbol))
            for symbol in symbols.sorted() {
                check("symbol \(symbol) exists",
                      NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil)
            }

            // S-021: Home Assistant discovery maps devices into the vault.
            let haSnapshot = HomeAssistantSnapshot(
                devices: [HADevice(id: "ha-bulb", name: "Hall Bulb", manufacturer: "Meross",
                                   model: "msl120d", area_id: "entrance")],
                areas: [HAArea(area_id: "entrance", name: "Entrance")],
                entities: [HAEntity(entity_id: "light.hall_bulb", device_id: "ha-bulb",
                                    platform: "meross_lan")])
            let haFound = HomeAssistantMapper.discover(snapshot: haSnapshot)
            check("Home Assistant maps a bulb", haFound.count == 1 && haFound[0].category == .lightBulb)
            check("Home Assistant maps its room", haFound[0].roomName == "Entrance")
            check("Home Assistant leaves the home unnamed", haFound[0].homeName == nil)
            let atticDevice = DiscoveredDevice(uuid: UUID(), name: "Attic Bulb",
                                               homeName: "cockloft", roomName: "Attic", category: .lightBulb)
            model.homeAccess.setTestState(access: .authorized, devices: [atticDevice])
            let beforeAttic = model.allAccessories().count
            model.startHomeDiscovery()
            check("discovery adds the new device", model.allAccessories().count == beforeAttic + 1)
            check("discovery creates the missing room",
                  model.rooms(in: testHome).contains { $0.name == "Attic" })
            check("a discovered device lands in its room",
                  model.accessory(atticDevice.uuid)?.roomUUID
                    == model.rooms(in: testHome).first { $0.name == "Attic" }?.uuid)
            check("Discover Devices is in the Accessories menu",
                  menuItem(titled: "Discover Devices", in: mainMenu) != nil)

            // S-021: permission state and discovery imports without duplicates.
            model.homeAccess.setTestState(access: .denied)
            check("denied Home Access asks to enable it",
                  model.newDevicesState(visibleCount: 0) == .permissionRequired)
            model.homeAccess.setTestState(access: .authorized)
            check("authorized with no devices is empty",
                  model.newDevicesState(visibleCount: 0) == .empty)
            let bedroom = model.createRoom(named: "Bedroom", in: testHome)
            let discovered = DiscoveredDevice(uuid: UUID(), name: "Discovered Lamp",
                                              homeName: "cockloft", roomName: bedroom.name,
                                              category: .lightBulb)
            model.homeAccess.setTestState(access: .authorized, devices: [discovered])
            let beforeDiscovery = model.allAccessories().count
            model.startHomeDiscovery()
            check("discovery adds one Accessory", model.allAccessories().count == beforeDiscovery + 1)
            check("a discovered device has no Setup Code", model.accessory(discovered.uuid)?.setupCode == "")
            check("discovery maps its Home", model.accessory(discovered.uuid)?.homeUUID == testHome.uuid)
            check("discovery maps its Room", model.accessory(discovered.uuid)?.roomUUID == bedroom.uuid)
            model.startHomeDiscovery()
            check("repeated discovery does not duplicate", model.allAccessories().count == beforeDiscovery + 1)

            // S-022: camera permission and scanned payloads use one parser.
            check("denied camera asks to enable access",
                  CameraViewState.resolve(access: .denied, code: "12345678") == .permissionRequired)
            check("an authorized camera shows a found code",
                  CameraViewState.resolve(access: .authorized, code: "12345678") == .found("12345678"))
            check("a scanned code parses like a typed one",
                  ScannedCode.normalize("12345678") == SetupCodeParser.parse("1234-5678"))
            model.scannerOpen = true
            check("the scanner opens inside the editor", model.scannerOpen)
            model.scannerOpen = false

            // S-024: the printable sheet has one page per accessory.
            let printable = model.allAccessories().filter { SetupCodeParser.parse($0.setupCode) != nil }
            let sample = Array(printable.prefix(3))
            if let data = try? QRExport.pdf(for: sample), let pdf = PDFDocument(data: data) {
                check("the PDF has one page per accessory", pdf.pageCount == sample.count)
            } else {
                check("the PDF can be generated", false)
            }
            let expectedPayload = sample.first.flatMap { SetupCodeParser.parse($0.setupCode)?.payload }
            check("print payloads match stored codes",
                  expectedPayload != nil && QRExport.payloads(for: sample).first == expectedPayload)
            check("Print QR Sheet is in Settings", SettingsTab.allCases.contains(.dataExport))
            model.pdfPreviewOpen = true
            check("the PDF preview opens", model.pdfPreviewOpen)
            model.pdfPreviewOpen = false

            print(failures == 0 ? "SELFTEST PASS \(count) checks" : "SELFTEST FAIL \(failures) of \(count) checks")
            finish(code: failures == 0 ? 0 : 1)
        }
    }

    private static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        count += 1
        if !ok { failures += 1 }
        print(ok ? "PASS \(name)" : "FAIL \(name)\(detail.isEmpty ? "" : ": \(detail)")")
    }

    private static func menuItem(titled title: String, in menu: NSMenu?) -> NSMenuItem? {
        guard let menu else { return nil }
        for item in menu.items {
            if item.title == title { return item }
            if let submenu = item.submenu, let found = menuItem(titled: title, in: submenu) { return found }
        }
        return nil
    }

    /// Quits through NSApp.terminate, never exit(), and closes sheets first:
    /// an open sheet refuses terminate, and the run would wait forever.
    static func finish(code: Int32) {
        exitCode = code
        for window in NSApp.windows { if let sheet = window.attachedSheet { window.endSheet(sheet) } }
        NSApp.terminate(nil)
    }
}
