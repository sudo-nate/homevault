# HomePass Clone — User Stories

Built from [docs/screens/INDEX.md](screens/INDEX.md).

---

## M1 Core Loop

### S-001 Launch into the three-column shell
As the user, I open the app and see the sidebar (`Maintenance`, `Homes`, `Devices`), the Accessories list, and the detail pane.
Screens: 01-main.png, 10-main-light.png
Acceptance:
- [snap] Sidebar shows `New Devices` (with badge count), `Homes`, and `All Accessories` selected by default.
- [snap] Middle pane shows `"No Accessories"` and `"Try adding a HomeKit or Matter device."` when empty.
- [snap] Detail pane shows a subtle centered house watermark when no Accessory is selected.
- [snap] Light and Dark Mode both render legible text and surfaces.
UX:
- Flow: Launch app -> lands on `All Accessories` in three-column split view -> select sidebar item or click `+`
- Surface: Sidebar page (main `NavigationSplitView` shell)
- States: empty `"No Accessories"` with `"Add Accessory"` button; populated list sorted by Room
- Words: `"New Devices"`, `"Homes"`, `"Devices"`, `"All Accessories"`, `"Add Accessory"`
- Access: `Tab` moves between sidebar, list, and detail; VoiceOver announces column roles and badge count.
Status: done

### S-002 Manually add an Accessory with a Setup Code
As the user, I add a new Accessory manually with a name, Setup Code, Home, Room, and Category.
Screens: 11-manual-add-device.png
Depends: S-001
Acceptance:
- [snap] Clicking `"Add Accessory"` (`+`) or `"Manually add a Device"` opens the `"New Accessory"` sheet with `Cancel` and `Save`.
- [self] Entering an 8-digit HomeKit Setup Code (`XXXX-XXXX`) or Matter code updates the live QR code plaque.
- [unit] Invalid Setup Codes (wrong length or non-numeric HomeKit code) show an inline validation error and disable `Save`.
- [self] Clicking `Save` dismisses the sheet, adds the Accessory to `All Accessories`, and selects it in the detail pane.
UX:
- Flow: `+` or `Command-N` -> `"New Accessory"` sheet -> name + `"Change Code"` + Home/Room/Category -> `Return` or `Save` adds row and closes sheet (`Esc` cancels)
- Surface: Sheet (one short task that must finish or cancel before going on)
- States: empty plaque `0000 0000`; error `"Enter an 8-digit HomeKit code or Matter code."` inline under code field; done selects new Accessory
- Words: `"New Accessory"`, `"Change Code"`, `"Home"`, `"Room"`, `"Category"`, `"Save"`, `"Cancel"`
- Access: Initial focus on Name field; `Esc` cancels, `Command-Return` saves; VoiceOver labels every picker and the QR plaque.
Status: done

### S-003 View Accessory detail and Setup Code QR plaque
As the user, I select an Accessory in the list to view its scannable QR Setup Code plaque, numeric code, and metadata in the detail pane.
Screens: 01-main.png, 08-edit-device-sheet.png
Depends: S-002
Acceptance:
- [snap] Selecting an Accessory displays its name, Category icon, Home/Room, scannable QR Setup Code plaque, and numeric code in the right detail pane.
- [snap] The QR plaque uses high-contrast black-on-white framing in both Light and Dark Mode so a phone camera can scan it.
- [unit] QR image generation encodes the exact HomeKit (`X-HM://...`) or Matter (`MT:...`) payload for the stored Setup Code.
UX:
- Flow: Click Accessory card/row -> detail pane updates immediately -> scan QR or click `"Edit…"`
- Surface: Inspector / detail column (shows details of the selection while people keep working)
- States: no selection shows house watermark; selected shows QR plaque, metadata (`Manufacturer`, `Model`, `Serial Number`), and `Notes`
- Words: `"Setup Code"`, `"Manufacturer"`, `"Model"`, `"Serial Number"`, `"Notes"`, `"Edit…"`
- Access: Arrow keys move selection in the list and update detail pane; VoiceOver reads the formatted Setup Code digits.
Status: done

### S-004 Edit an Accessory's Setup Code, metadata, and notes
As the user, I edit an existing Accessory's Setup Code, Manufacturer, Model, Serial Number, Home/Room, or Notes.
Screens: 08-edit-device-sheet.png
Depends: S-003
Acceptance:
- [snap] Opening Edit shows `"Editing <Name>"` with `Cancel`, `Save`, the QR plaque + `"Change Code"`, metadata fields, and `Notes`.
- [self] Changing any field and clicking `Save` updates the Accessory in the list and detail pane.
- [self] Clicking `Cancel` or pressing `Esc` discards unsaved changes.
UX:
- Flow: Detail `"Edit…"` or double-click card -> `"Editing <Name>"` sheet -> edit fields -> `Save` updates detail (`Esc` cancels)
- Surface: Sheet (one short task that must finish or cancel before going on)
- States: error inline if Setup Code is invalid; done updates detail view immediately
- Words: `"Editing <Name>"`, `"Change Code"`, `"Manufacturer"`, `"Model"`, `"Serial Number"`, `"Notes"`, `"Save"`, `"Cancel"`
- Access: Logical tab order across fields; `Esc` cancels; VoiceOver announces field labels.
Status: done

### S-005 Delete an Accessory with confirmation
As the user, I delete an Accessory I no longer own after confirming.
Screens: 01-main.png
Depends: S-003
Acceptance:
- [self] Choosing Delete (menu, `Delete` key, or context menu) opens a confirmation dialog `"Delete <Name>?"` with `"Delete"` and `"Cancel"`.
- [self] Confirming removes the Accessory from the list and clears or advances the detail selection.
UX:
- Flow: Select Accessory -> `Edit > Delete` or `Backspace` -> confirmation dialog -> `"Delete"` removes Accessory (`Esc` cancels)
- Surface: Confirmation dialog (rare action that destroys data and cannot be undone)
- States: empty state returns when last Accessory is deleted
- Words: `"Delete <Name>?"`, `"This removes the saved Setup Code from HomePass."`, `"Delete"`, `"Cancel"`
- Access: `Esc` cancels; destructive button clearly labeled `"Delete"`.
Status: done

### S-006 Persist Accessories, Homes, and Rooms across restarts
As the user, my saved Accessories, Setup Codes, Homes, and Rooms remain intact after quitting and relaunching the app.
Screens: 01-main.png
Depends: S-002
Acceptance:
- [unit] Saving, editing, and deleting an Accessory persists to local SwiftData storage.
- [self] Relaunching the app restores all saved Accessories, Homes, and Rooms without data loss.
UX:
- Flow: Automatic on every Save/Delete; no user action required
- Surface: Inline / background persistence
- States: error banner if store fails to open
- Words: `"Unable to load saved accessories."`
- Access: N/A (background).
Status: done

---

## M2 Organize & Discover

### S-007 Browse Accessories by Home in the sidebar
As the user, I click a Home under `Homes` in the sidebar to view only Accessories in that Home, grouped by Room.
Screens: 03-home-cockloft.png
Depends: S-006
Acceptance:
- [snap] Selecting a Home highlights it in the sidebar and shows `"No Devices in <Home>"` when empty, or room-grouped cards when populated.
Status: done

### S-008 Filter Accessories by Apple Home status
As the user, I click the `Filter` button to filter by `All`, `In Apple Home`, or `Not in Apple Home`.
Screens: 05-filter-menu.png
Depends: S-007
Acceptance:
- [snap] Clicking `Filter` opens a menu with `All` (checked by default), `In Apple Home`, and `Not in Apple Home`.
- [self] Selecting a filter updates the visible Accessories list and shows a checkmark on the active choice.
Status: done

### S-009 View discovered devices in New Devices
As the user, I open `New Devices` in the sidebar to see HomeKit/Matter devices in my Homes that do not yet have a saved Setup Code.
Screens: 02-new-devices.png, 09-new-devices-light.png
Depends: S-007
Acceptance:
- [snap] `New Devices` shows a badge with the count of unlinked devices and groups cards by Home and Room.
- [snap] Clicking any unlinked device card opens `"Editing <Name>"` to attach its Setup Code; once saved, it moves out of `New Devices`.
Status: done

### S-010 Pick a discovered device from Add Device sheet
As the user, I click `+` (`Add Device`) to open `"Pick a Device"`, filter it if needed, and select a discovered device or switch to manual entry.
Screens: 04-add-device.png
Depends: S-009
Acceptance:
- [snap] Clicking `+` opens the `"Pick a Device"` sheet with `Cancel`, `Filter`, and room-grouped device cards.
- [self] Selecting a card opens `"Editing <Name>"` pre-filled with its Home, Room, Category, and metadata.
Status: done

### S-011 Manage Homes and Rooms
As the user, I create or rename Homes and Rooms when adding or organizing Accessories manually.
Screens: 11-manual-add-device.png
Depends: S-002
Acceptance:
- [self] Users can add a new Home or Room inline from the Home/Room picker when none exist yet.
Status: done

---

## M3 Speed & Search

### S-012 Search Accessories
As the user, I type in a search field (`Cmd+F`) to filter Accessories by name, room, manufacturer, or model.
Screens: 01-main.png
Depends: S-003
Acceptance:
- [self] Pressing `Cmd+F` focuses search and filters the Accessories list live as the user types.
Status: done

### S-013 Copy Setup Code with one click or Cmd+C
As the user, I copy the selected Accessory's Setup Code to the clipboard with a single click or `Cmd+C`.
Screens: 08-edit-device-sheet.png
Depends: S-003
Acceptance:
- [self] Clicking the Setup Code or pressing `Cmd+C` copies the 8-digit code and shows brief `"Copied"` feedback.
Status: done

### S-014 Keyboard navigation and menu commands
As the user, I navigate the sidebar, list, and sheets with standard macOS shortcuts (`Cmd+N`, `Esc`, `Cmd+W`, arrow keys).
Screens: 01-main.png
Depends: S-002, S-003
Acceptance:
- [self] `Cmd+N` opens New Accessory, `Esc` dismisses active sheets/menus, and `File`/`Edit`/`View`/`Window` menu commands work.
Status: done

---

## M4 Data & System

### S-015 Export Accessories backup
As the user, I export all saved Accessories and Setup Codes as JSON (and/or printable PDF of QR codes) from `File > Export As…` or `Settings > Data Export`.
Screens: 06-settings.png
Depends: S-006
Acceptance:
- [unit] Exported JSON contains all Accessories, Homes, Rooms, Setup Codes, and metadata.
- [self] Export opens a standard macOS save panel and writes a valid file.
Status: done

### S-016 Import Accessories backup
As the user, I import a previously exported HomePass JSON backup to restore my codes.
Screens: 06-settings.png
Depends: S-015
Acceptance:
- [unit] Importing valid JSON restores missing Accessories without duplicating existing ones.
Status: done

### S-017 Custom Fields on Accessories
As the user, I define custom key/value fields (e.g. Purchase Date, Warranty, IP Address) in Settings and fill them in on any Accessory.
Screens: 06-settings.png, 08-edit-device-sheet.png
Depends: S-004
Acceptance:
- [self] Adding a Custom Field in Settings makes it editable in `"Editing <Name>"` and visible in the detail pane.
Status: done

---

## M5 Polish

### S-018 Settings window
As the user, I open `HomePass > Settings…` (`Cmd+,`) to access Data Export, Import, and Custom Fields without paywall locks.
Screens: 06-settings.png
Depends: S-015, S-017
Acceptance:
- [snap] Settings opens in a clean 400pt-wide grouped window with `Custom Fields` and `Data Export` unlocked and functional.
Status: done

### S-019 About window
As the user, I open `HomePass > About HomePass` to see the app icon, name, and version.
Screens: 07-about.png
Depends: S-001
Acceptance:
- [snap] About window displays the app icon, title, and version string.
Status: done

### S-020 App icon and Light/Dark Mode polish (doing)
As the user, the app has a custom macOS icon and polished Light/Dark Mode styling across all views.
Screens: 07-about.png, 09-new-devices-light.png, 10-main-light.png
Depends: S-001
Acceptance:
- [snap] App icon renders cleanly and all main/sheet views look crisp in both Light and Dark Mode.
Status: done

---

## Dropped

- **HomePass+ subscription & 3-day free trial upsell banner** (`06-settings.png`) — Vendor monetization; all features (`Custom Fields`, `Data Export`) are unlocked by default.
- **Rate HomePass / Share HomePass / Contact Developer** (`06-settings.png`) — Vendor store/support links not needed in personal rebuild.
- **More from Pearce Media (`HomeCam` cross-promo)** (`06-settings.png`) — Vendor cross-promotion.

---

## Later (version two)

Taken from `docs/BRIEF.md` > "Not in version one" and the "and/or printable PDF"
clause of S-015. These are real jobs, not vendor features, so they are backlog
rather than dropped. Acceptance lines name the check and the snapshot page that
will show the result. No UX block yet: `improve-loop` adds it just before each
story is built.

### S-021 Discover live accessories from Home Assistant
As the user, I open `New Devices` and see real accessories from my Home Assistant that have no saved Setup Code, without typing them myself.
Screens: `docs/screens/02-new-devices.png`, snapshot page `newDevices` and `editor-new`
Depends: S-009
Acceptance:
- [manual] On a Mac with Home Assistant configured, the `New Devices` badge matches devices in Home Assistant without a saved code.
- [self] With no host or token, or when Home Assistant cannot be reached, a clear "Enable Home Access" state shows the reason and opens Settings instead of an empty list, and the app still works offline.
- [unit] A discovered accessory maps to the local Home/Room/Category names from the vault when they match; the same physical device reported twice maps to one row.
UX:
- Flow: Settings > Home Assistant -> enter host and token -> `Test Connection` -> open `New Devices` -> discovered devices fill the list -> click a device -> `Editing <Name>` sheet -> save a Setup Code -> device leaves `New Devices`; without a connection -> `Enable Home Access` state -> Open Settings -> list fills on return
- Surface: the existing `New Devices` sidebar page plus its `Editing <Name>` sheet; connection trouble is an inline empty state, never an alert
- States: loading `Searching for devices…` with a progress indicator; not connected `Enable Home Access` with `Open Settings`; no results `No New Devices` with `Add Accessory`; found devices grouped by Home and Room
- Words: `Home Access`, `Enable Home Access`, `Open Settings`, `Searching for devices…`, `No New Devices`, `New Devices`, `Home Assistant`, `Test Connection`
- Access: `Tab` moves through the sidebar, list, and sheet; `Esc` cancels the sheet; VoiceOver announces the permission state and the device badge count
Status: done
Notes: `HMHomeManager` is in the Mac Catalyst SDK, not the macOS SwiftPM SDK, so live discovery reads Home Assistant over its WebSocket API instead (decision Dec 10, 2026: the $99/year Developer Program membership a Catalyst port needs was not worth it for this). The token lives in the Mac Keychain; the host defaults to `homeassistant.local:8123`. Verified live Dec 10, 2026 against Home Assistant 2026.12.1: 175 devices, 9 areas, 1,325 entities, 55 discovered after filtering and dedupe. Devices with no HomeKit/Matter platform still appear, because this Home Assistant has none; the same TV reported by two integrations can appear twice. Evidence: 26 unit tests (8 new mapping tests), 119 self-test checks, 38 snapshots in light/dark reviewed, grid checks PASS.

### S-022 Scan a QR setup code with the camera (doing)
As the user, I open the Change Code field and scan a printed HomeKit or Matter code with the Mac camera instead of typing it.
Screens: snapshot page `editor-new`, `editor-edit`
Depends: S-002
Acceptance:
- [manual] With camera permission granted, holding a code to the camera fills the Setup Code field and the QR plaque updates live.
- [self] A denied or missing camera permission leaves manual entry fully usable and explains why scanning is unavailable.
- [unit] A scanned payload is parsed by the same `SetupCodeParser` used for typed codes, with no duplicate code model.
UX:
- Flow: Detail `Edit…` -> `Change Code` -> `Scan with Camera` sheet -> Camera Access granted -> hold the code in view -> Setup Code field fills -> `Save` returns to the detail pane; denied -> `Enable Camera Access` state -> `Open Settings` -> try again
- Surface: a sheet opened from the editor; permission is an inline state in that sheet, never an alert
- States: loading `Starting camera…`; denied `Enable Camera Access` with `Open Settings`; no code found `Looking for a QR code…`; found `Code found` with the formatted code
- Words: `Camera Access`, `Enable Camera Access`, `Scan with Camera`, `Starting camera…`, `Looking for a QR code…`, `Code found`
- Access: `Esc` cancels the scanner sheet and keeps the typed code; VoiceOver announces the permission state and when a code is found
Status: todo
Blocked: the `[manual]` scan check needs a Mac with a camera and Camera Access granted. The scanner UI, permission state, AVMetadataOutput QR decoding, shared parser, and both snapshot states are built and tested (18 unit tests, 107 self-test checks).

### S-023 Sync the vault across Macs with iCloud
As the user, I sign in with my Apple Account on two Macs and my accessories, Homes, Rooms, and Custom Fields appear on both without importing a file.
Screens: snapshot page `settings-dataExport`, `allAccessories`
Depends: S-016
Acceptance:
- [manual] An accessory added on one Mac appears on the other within a minute, with the same Setup Code and Custom Fields.
- [self] Two containers with different uuids merge without duplicating an existing accessory; local offline edits queue and apply on reconnect.
- [snap] Settings shows sync status and an offline badge, and never shows a paywall or upgrade prompt.
Status: todo
Blocked: CloudKit needs an iCloud container entitlement and a signed build with an Apple Account; the current ad-hoc-signed local-only build cannot exercise sync.

### S-024 Export a printable QR code sheet
As the user, I export a PDF of QR plaques for all accessories so I can print and stick one on each device.
Screens: snapshot page `pdf-preview` (new page to add to `Snapshot.swift`), `detail`
Depends: S-015
Acceptance:
- [snap] A `PDF Preview` page shows one high-contrast plaque per accessory with its name and formatted code.
- [unit] The generated PDF has one page per accessory and embeds the exact `X-HM://` or `MT:` payload for each.
- [self] The export uses the same `QRCodeRenderer` as the detail pane, so app and print codes cannot drift.
UX:
- Flow: Settings > Data Export > `Print QR Sheet…` -> preview of the first page -> `Save PDF` -> standard save panel -> PDF written, preview closes
- Surface: a sheet with a preview and Save/Cancel, opened from Settings and File > Export QR Sheet…
- States: empty `No Accessories to Print` with `Add Accessory`; preview shows page 1 of N and the first code; saved `PDF Saved` feedback stays in the same frame
- Words: `Print QR Sheet`, `Save PDF`, `Page 1 of N`, `PDF Saved`, `No Accessories to Print`
- Access: `Tab` reaches Cancel then Save PDF; `Esc` cancels; VoiceOver reads the page count and each accessory name on the preview
Status: done

