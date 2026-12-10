# Architecture review — 2026-12-09

Check-in at the end of M1. Survey: `CLAUDE.md`, `docs/FIXLOG.md`, git hot spots,
file sizes, duplicate private types. No `ARCHITECTURE.md` or `docs/adr/`
existed before this review.

## Pairing rules live in the UI target  [Worth exploring]

Files: `Sources/HomeVault/Models.swift` (335 lines), `Sources/HomeVaultKit/SetupCode.swift`
Signal: pure logic inside a `@MainActor` app type (`PairingProtocol.from`); a
library target already exists for exactly this kind of rule.
Problem: a rule that decides HomeKit vs Matter cannot be unit tested without the
app target, and M4 import/export will need the same decision from another path.
Proposal: move `PairingProtocol` into `HomeVaultKit` beside `SetupCode` and
`AccessoryCategory`, and test `from(_:)` there. About 12 lines moved.
Benefits: one place for pairing vocabulary; no app import in tests.
Proof of same behavior: existing 7 unit tests and 21 self-test checks.
Plan: one commit — move the enum, update imports, add the test.

## AppModel mixes navigation with persistence  [Worth exploring]

Files: `Sources/HomeVault/Models.swift` (AppModel, ~150 lines)
Signal: one `@Observable` object owns selection, sidebar page, editor target,
delete dialog, undo manager, settings tab, and all CRUD. M2 adds filters and
home/room management; M4 adds import/export.
Problem: a view that only needs `settingsTab` observes a model that changes on
every selection, and a command that needs "delete the selected row" depends on
UI state to find its target.
Proposal: two interfaces in the same target — `VaultStore` (CRUD, fetch, undo,
knows `ModelContext`) and `VaultNavigation` (sidebar, selection, editor, dialog).
`AppModel` composes both and exposes the old surface during the move.
Benefits: CRUD becomes callable from the self-test and later the CLI; navigation
state can change without triggering a store save.
Proof of same behavior: self-test checks that exercise save, edit, delete, undo,
and persistence unchanged; light/dark snapshots byte-for-byte.
Plan: one commit per step — introduce `VaultStore`, move CRUD, then split navigation.

## QR rendering sits beside its view  [Speculative]

Files: `Sources/HomeVault/UI/SetupCodePlaque.swift` (55 lines)
Signal: Core Image work in the app target.
Problem: none today. It becomes real when M4 exports a printable QR sheet or a
CLI writes QR files, and both would need the renderer from a UI file.
Proposal: move `QRCodeRenderer` into a small `HomeVaultEngine` target with tests
for payload-to-image determinism.
Benefits: one renderer for app, export, and CLI.
Proof of same behavior: snapshot plaques in both modes.
Plan: one commit — new target, move renderer, update the app import.

## Top recommendation

None is **Strong** today. The app is ~2,000 lines across two targets, no file is
over 600 lines, and M1 has no repeated bug pattern. Continue with M2 and revisit
before M4 (import/export), when the second and third cards gain a second caller.

## Considered, not recommended

- Splitting into four targets now: there is no CLI, engine, or second contributor.
  A hypothetical seam has no adapter to prove it.
- A protocol for the store with one conformer: no test adapter exists yet.
- Moving SwiftData `@Model` types into `HomeVaultKit`: it would drag SwiftData
  into pure tests for no current gain.

## M2 follow-up (same day)

Survey after M2: `Models.swift` grew to 384 lines (still under the 600-line
signal), no file over 400 lines otherwise, no duplicate private structs, no
new fix-log entries. `SelfTest.swift` is the hottest file (8 commits), which is
expected: each story adds checks there.

### Filter menu appears in two views  [Worth exploring]

Files: `Sources/HomeVault/UI/AccessoryList.swift` (123 lines),
`Sources/HomeVault/UI/DevicePicker.swift` (90 lines)
Signal: the same `Menu > Picker` block, including all three titles and the
inline picker style, is copy-pasted in both views.
Problem: adding a fourth filter choice or changing its label means editing two
views; they can drift.
Proposal: one `AccessoryFilterMenu` view bound to a `Binding<AccessoryFilter>`,
used by both callers. About 15 lines, one new file.
Benefits: locality for filter wording; the next view that needs a filter gets
the same control.
Proof of same behavior: 33 self-test checks and light/dark snapshots of both
surfaces unchanged.
Plan: one commit — add the view, replace both copies.

### AppModel is approaching a split  [Worth exploring]

Files: `Sources/HomeVault/Models.swift` (384 lines)
Signal: `AppModel` now owns filter state, picker presentation, navigation,
CRUD, undo, and settings; M3 adds search and copy.
Problem: a view that only needs `filter` observes a model that also saves data.
Proposal: unchanged from the card above — separate `VaultStore` from
`VaultNavigation` when M4 import/export arrives.
Proof of same behavior: self-test and snapshots unchanged.
Plan: one commit per step, after M4 makes the second caller real.

### Top recommendation after M2

Still none **Strong**. The filter-menu card is small and safe, but it can wait
until a third view needs the filter. Continue with M3; revisit at M4 together
with the existing cards.

## M3 follow-up (same day)

Survey after M3: `Models.swift` is 412 lines (under the 600-line signal),
`SelfTest.swift` is 228 lines with 51 checks, and it is the hottest file
(11 commits). No duplicate private types and no new fix-log area.

### Self-test checks share one mutable story  [Worth exploring]

Files: `Sources/HomeVault/SelfTest.swift` (228 lines)
Signal: three self-test failures came from earlier checks changing selection,
row counts, or manufacturer values that later checks assumed; the same kind of
bug happened twice.
Problem: adding a check requires reading the whole file to know what state is
left behind, and a failure in one check cascades into later ones.
Proposal: one `@MainActor func check_<StoryID>()` per story, each with its own
setup on a fresh in-memory store, and a list of functions the runner calls.
Benefits: checks can be read and reverted one story at a time; no order
coupling; M4 import/export gets its own store.
Proof of same behavior: all 51 checks pass before and after, with the same
names printed.
Plan: one commit — introduce the runner list, move checks into functions,
then switch each function to its own store.

### AppModel nears the 400-line mark  [Worth exploring]

Files: `Sources/HomeVault/Models.swift` (412 lines)
Signal: search, copy feedback, filter, picker state, navigation, CRUD, and undo
all live in one `@Observable` object.
Problem: views that only need search re-render when the store saves.
Proposal: unchanged — split `VaultStore` from `VaultNavigation` when M4's
import/export becomes the second non-UI caller.
Proof of same behavior: 51 self-test checks and snapshots unchanged.
Plan: one commit per step, after M4.

### Top recommendation after M3

None **Strong**. The self-test card is the most valuable, but it can land with
the M4 work rather than interrupt the milestone. Continue with M4, then do the
test split and the store split together if M4 confirms both callers.

## M4 / final check-in (same day)

Survey after M4: 20 of 20 stories done. `Models.swift` grew to 505 lines (still
under the 600-line signal), `SelfTest.swift` to 284 lines with 71 checks, and
both are the hottest files. No duplicate private structs. `HomeVaultKit` now has
a second consumer (the self-test and the export/import panels) and a second
target's worth of pure rules.

### Split AppModel into VaultStore and VaultNavigation  [Strong]

Files: `Sources/HomeVault/Models.swift` (505 lines)
Signal: crossed 500 lines; M4 added import/export, so there are now three
non-UI callers of CRUD (File menu, Settings, self-test) plus the views. The
review from M2 and M3 predicted this second caller.
Problem: `AppModel` mixes document operations (save, edit, delete, undo,
import, export, fetch) with transient UI state (sidebar, filter, search,
selection, editor, dialogs, feedback). A view that only needs `searchText`
observes a model that also writes the store; a self-test that only needs CRUD
has to build an `AppModel` with UI state it never uses.
Proposal:

```swift
@MainActor final class VaultStore {
    let context: ModelContext
    func allHomes() -> [Home]
    func allRooms() -> [Room]
    func allAccessories() -> [Accessory]
    func accessory(_ uuid: UUID?) -> Accessory?
    func saveNew(_ draft: AccessoryDraft) -> UUID
    func update(_ uuid: UUID, with draft: AccessoryDraft)
    func delete(_ uuid: UUID, undo: UndoManager?)
    func restore(_ backup: AccessoryBackup)
    func importBackup(_ document: BackupDocument) -> Int
    func backupDocument() -> BackupDocument
}

@MainActor final class VaultNavigation {   // sidebar, filter, search,
    var sidebar: SidebarItem?              // selection, editor, dialogs
    var filter: AccessoryFilter
    var searchText: String
    func visibleAccessories(_ all: [Accessory], page: SidebarItem) -> [Accessory]
}

@Observable @MainActor final class AppModel {   // composes both, keeps old surface
    let store: VaultStore
    let navigation: VaultNavigation
}
```

Benefits: CRUD has one interface for the UI, menus, Settings, and tests;
navigation changes no longer invalidate a store-bound view; the next feature
(search scopes, batch import) lands in one layer.
Proof of same behavior: 71 self-test checks print the same PASS lines, 11
unit tests pass, and all 26 light/dark snapshots are unchanged byte for byte.
Plan: one commit per step — add `VaultStore` and move CRUD, add
`VaultNavigation` and move view state, then leave `AppModel` as a thin
composition that forwards the existing names so no view changes at once.

### Split the self-test into per-story functions  [Worth exploring]

Files: `Sources/HomeVault/SelfTest.swift` (284 lines)
Signal: three test failures came from earlier checks leaving selection, row
counts, or metadata changed; the same kind of bug happened three times.
Problem: adding a check means reading the whole file to know what state is left
behind; one failure cascades.
Proposal: one `@MainActor func check_<StoryID>()` per story, each with fresh
setup, called from a list in the runner.
Benefits: checks can be read and reverted one story at a time.
Proof of same behavior: the same 71 PASS lines.
Plan: one commit after the store split, since each function can then use its
own `VaultStore`.

### Top recommendation — chosen and completed

**Split AppModel into VaultStore and VaultNavigation.** Done in two commits:
`c0fda30` extracted the store, and the next commit extracted navigation.
Proof after both: 71 self-test checks print the same PASS lines, 11 unit tests
pass, 30 light/dark snapshots match structurally, and all grid checks PASS.
`AppModel` is now a thin composition that forwards the old names, so no view
changed. The self-test split is left for later.

Proof note: snapshot PNG bytes are not stable between runs (the About window's
build string changes on each build, and window activation varies), so visual
comparison replaced byte-for-byte matching.

### Considered, not recommended at the end

- Rewriting search as Core Data predicates: current filtering is correct and
  fast at this size; no benchmark shows a need.
- A printable QR PDF export (S-015 mentioned "and/or"): not required by the
  acceptance criteria; JSON covers the full backup job.
- Live HomeKit discovery: explicitly out of scope in `docs/BRIEF.md`.
