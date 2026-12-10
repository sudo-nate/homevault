# Fix log

## SwiftData macro plugin not found

- Symptom: `./build.sh` failed with `external macro implementation type 'SwiftDataMacros.PersistentModelMacro' could not be found`, even though the scaffold was unchanged.
- Cause: `xcode-select` pointed at the Command Line Tools, which do not ship the SwiftData macro plugin. Xcode is installed at `/Applications/Xcode.app`.
- Fix: `build.sh` exports `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` when Xcode exists and the caller did not choose a developer dir.
- Rule: build SwiftData apps with Xcode's developer dir; never rely on the Command Line Tools for `@Model`.

## Self-test hung after finishing

- Symptom: every self-test check printed PASS, but the app never quit.
- Cause: `delete(uuid:)` left `deleteCandidate` set, so the confirmation dialog stayed open and `NSApp.terminate` was refused.
- Fix: `delete(uuid:)` clears `deleteCandidate` after removing the accessory; `SelfTest.finish` also ends attached sheets.
- Rule: clear dialog state inside the action that completes it, not only from the Cancel button.

## Command-C silently lost its shortcut

- Symptom: the Copy Setup Code menu item existed but its `NSMenuItem.keyEquivalent` was empty, so Command-C went to the standard Edit > Copy instead.
- Cause: SwiftUI drops a `.keyboardShortcut` that duplicates a standard menu command.
- Fix: `AppKeyMonitor` installs a local `NSEvent` monitor for Command-C while no text field has focus, and `AppModel.copyCode` writes the canonical code to the pasteboard with brief feedback.
- Rule: never rely on a SwiftUI keyboard shortcut already owned by a standard menu item; use a local key monitor or choose a different shortcut.

## Icon tools could not find actool or ictool

- Symptom: `tools/make_icon.sh` failed with `unable to find utility "actool"` and `tools/icon_review.sh` with "ictool not found", although Xcode was installed.
- Cause: `xcode-select` pointed at the Command Line Tools; both utilities live inside Xcode and Icon Composer.
- Fix: both scripts export `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` when Xcode exists and the caller did not choose a developer dir.
- Rule: any script that calls `xcrun` or reads `xcode-select -p` must use Xcode's developer dir when Xcode is installed.

## Snapshots showed no sidebar

- Symptom: every page snapshot lost the NavigationSplitView sidebar, leaving only the list and detail columns.
- Cause: SwiftUI persists the split view's column frames (including "collapsed") in the `NSSplitView Subview Frames main, SidebarNavigationSplitView` UserDefaults key. `tools/snap.sh` cleared saved window state files but not that key.
- Fix: `tools/snap.sh` deletes that key before every run.
- Rule: clear persisted split-view and column state in the test harness, not just saved window state files.

## An unrequested focus ring on Cancel

- Symptom: the Edit accessory and Pick a Device sheets opened with a blue focus ring on Cancel; only New Accessory should focus a field on open.
- Cause: AppKit gave the Cancel button initial focus when no field was focused.
- Fix: the editor applies `.noInitialFocus()` for edit mode only, and DevicePicker applies it always. New Accessory keeps focusing its Name field.
- Rule: every sheet that is not a typing task gets `.noInitialFocus()`.

## Outlet accessories had no icon

- Symptom: the self-test reported `FAIL symbol plug exists`, and Outlet rows rendered without an icon.
- Cause: `plug` is not an SF Symbol on macOS 26; `powerplug` is.
- Fix: `AccessoryCategory.outlet` now uses `powerplug`, and the self-test checks that every symbol used by the app and its categories exists.
- Rule: add every SF Symbol name to the self-test's symbol check before shipping.
