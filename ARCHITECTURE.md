# Architecture

## Targets and dependency direction

```text
HomeVault (SwiftUI app, menus, windows, self-test, snapshots)
   -> HomeVaultKit (pure rules: setup codes, categories, title cleanup)
```

`HomeVaultKit` knows nothing about SwiftUI, SwiftData, or AppKit. App code adds
the persistence, navigation, and presentation layers on top of it.

## Layers

| Layer | Where | Interface |
| --- | --- | --- |
| Rules | `Sources/HomeVaultKit/` | `SetupCodeParser`, `AccessoryCategory`, `ItemTitle` |
| Models | `Sources/HomeVault/Models.swift` | `Accessory`, `Home`, `Room`, `AccessoryDraft`, `AccessoryBackup` |
| Document store | `Sources/HomeVault/VaultStore.swift`, `Models.swift` | `VaultStore` (fetch, insert, edit, delete, undo data, backup) |
| Navigation | `Sources/HomeVault/VaultNavigation.swift` | `VaultNavigation` (sidebar, filter, search, selection, sheets, dialogs) |
| Composition | `Sources/HomeVault/Models.swift` | `AppModel` composes the two and forwards every name to callers |
| Views | `Sources/HomeVault/UI/`, `ContentView.swift` | `Sidebar`, `AccessoryList`, `AccessoryDetail`, `AccessoryEditor`, `DevicePicker` |
| List rules | `Sources/HomeVault/Models.swift` | `AccessoryFilter`, `AppModel.visibleAccessories(_:page:)`, `searchText` |
| Key commands | `Sources/HomeVault/UI/KeyCommands.swift` | `AppKeyMonitor` for shortcuts owned by standard menus |
| Discovery seam | `Sources/HomeVaultKit/HomeDiscovery.swift`, `HomeVault/HomeDiscoveryService.swift` | permission state, discovered devices, Home Assistant adapter hook |
| Home Assistant | `Sources/HomeVaultKit/HomeAssistantMapping.swift`, `HomeVault/HomeAssistantClient.swift`, `HomeVault/HomeAssistantSettings.swift` | WebSocket registry lists, pure device mapping, Keychain token, Settings tab |
| Scanning | `Sources/HomeVaultKit/CameraScanning.swift`, `HomeVault/UI/ScanCodeView.swift` | camera permission state, shared QR parser, AVMetadataOutput preview |
| Print export | `Sources/HomeVault/UI/QRExport.swift`, `QRPreviewSheet.swift` | one PDF page per accessory, same QR renderer as the detail pane |
| Theme and grid | `Sources/HomeVault/UI/Theme.swift`, `Grid.swift`, `WindowBehavior.swift` | `Palette`, `Space`, `.noInitialFocus()`, `.fitsContent()` |
| Test hooks | `Sources/HomeVault/SelfTest.swift`, `Snapshot.swift`, `SeedData.swift` | launch flags and `APP_STORE` only |

Everything runs on the main actor by default (Swift 6.2 `defaultIsolation`).
Pure rules in `HomeVaultKit` are nonisolated and `Sendable`.

## Seams today

- `APP_STORE` swaps the SwiftData file for tests and snapshots.
- `APP_ACCENT` swaps the accent theme without editing views.
- `SetupCodeParser` is the single seam between what a person types and what a
  phone scans. Unit tests and the self-test call it from outside the views.
- `AccessoryDraft` is the seam between the editor sheet and the store: Cancel
  throws the value away, Save applies it in one call.
- `HomeAssistantMapper` is the seam between Home Assistant and the vault:
  registry records go in, `DiscoveredDevice` rows come out, and the client
  never sees the vault. The token never leaves the Keychain, and discovery
  always degrades to the local data when Home Assistant is not there.

## Data flow

```text
menu / toolbar / list -> AppModel -> VaultStore -> ModelContext -> HomeVault.store
                             |          |
                             |          +-> BackupDocument (HomeVaultKit)
                             +-> VaultNavigation -> MenuState -> menu commands
```

`VaultNavigation.selection` mirrors into `MenuState` so SwiftUI `Commands`,
which do not observe `@Observable` models, can enable or disable the Delete
item. `AppModel` owns undo coordination so an undone delete also restores the
selection; `VaultStore.restore` only restores data.

## Rules to keep

- Views never hard-code accents, radii, or durations; they use `Palette`,
  `Space`, and the window behavior modifiers.
- Selection and lookup use the app's `uuid`, never `persistentModelID`.
- Every new stored property has a default so an existing store keeps loading.
- No test or snapshot ever points at the real database in
  `~/Library/Application Support/HomeVault/`.

See `docs/architecture-review-2026-12-09.md` for candidates to revisit at M4.
