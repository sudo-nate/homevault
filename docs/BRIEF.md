# HomeVault

A local, offline macOS vault for storing, organizing, and scanning HomeKit and Matter accessory setup codes.

## Replaces

HomePass.app (subscription-gated `HomePass+` features like Custom Fields and Data Export).

## Main jobs

1. Store HomeKit (8-digit `XXXX-XXXX`) and Matter pairing codes with scannable QR plaques and device metadata (`Manufacturer`, `Model`, `Serial Number`, `Notes`, `Custom Fields`).
2. Organize accessories by `Home` and `Room` in a fast three-column macOS interface (`All Accessories`, `Homes`, `Filter` by Apple Home status).
3. Search, copy setup codes in one click (`Cmd+C`), and import/export full JSON backups.

## Data

- `Home`: `id`, `name`, `rooms`
- `Room`: `id`, `name`, `home`
- `Accessory`: `id`, `name`, `home`, `room`, `category`, `protocol` (`HomeKit` | `Matter`), `inAppleHome`, `setupCode`, `manufacturer`, `model`, `serialNumber`, `notes`, `customFields`

## Shape

Three-column `NavigationSplitView` sidebar window, macOS 26 or later (native SwiftUI + SwiftData).
Local data. Works offline. No accounts, no subscriptions, no telemetry.

## System hooks

Standard macOS menu bar commands (`Cmd+N`, `Cmd+F`, `Cmd+C`, `Cmd+,`), JSON export/import via save/open panels.

## Reference

`HomePass.app` (`docs/screens/INDEX.md` and `docs/screens/01-main.png`–`11-manual-add-device.png`).

## Look

Native macOS look with a Purple brand accent (matching `HomePass.app`), high-contrast black-on-white QR code plaques, and full Light/Dark Mode support.

## Not in version one

- Live Apple Home (`HMHomeManager`) discovery (requires Mac Catalyst; V1 uses local Homes/Rooms + JSON import/export)
- iCloud sync across devices (later: CloudKit)
- Camera QR scanning on Mac (manual code entry + generated scannable QR plaques in V1)
- Subscriptions, paywalls, or cross-promotion (`HomePass+` dropped)
