# HomePass Screen Index

Walkthrough of `HomePass.app` (`com.aaronpearce.HomePass`, Version 2.2.4 (385)), captured on macOS in Dark Mode and Light Mode.

## 01-main.png

- **Page:** All Accessories (default view, empty state).
- **Reached from:** App launch / Sidebar > Devices > All Accessories.
- **Layout:** Three-column split view. Left sidebar (with `Maintenance`, `Homes`, `Devices` sections and bottom `+` Add Device button); middle content list (`All Accessories` header, centered empty state, bottom-right `Filter` circular button); right detail pane (subtle centered house watermark when no accessory is selected).
- **Elements:** Sidebar items (`New Devices` with warning triangle icon and count badge `46`; `cockloft` home row; `All Accessories` selected with purple pill), empty state (`Square Grid 3x3` icon, `"No Accessories"`, `"Try adding a HomeKit or Matter device."`).
- **Actions:** Select sidebar item, click `+` (Add Device), click Filter button.
- **Shortcuts seen:** None.

## 02-new-devices.png

- **Page:** New Devices (discovered HomeKit/Matter devices without saved setup codes).
- **Reached from:** Sidebar > Maintenance > New Devices.
- **Layout:** Left sidebar + middle scrollable grid of device cards grouped by Home (`cockloft`) and Room (`Bathroom`, `Bedroom`, `Default Room`, `Entrance`, `Grow Lights`, `Homebridge`), plus `"Manually add a Device"` button at the bottom; right detail pane remains empty.
- **Elements:** Section headers per Home and Room; 2-column (or responsive) rounded device cards with SF Symbol category icon (TV, sensor, light bulb, switch, outlet, bridge) and device name.
- **Actions:** Click any device card to open its Edit sheet and attach a setup code; click `"Manually add a Device"` to create a blank entry.
- **Shortcuts seen:** None.

## 03-home-cockloft.png

- **Page:** Home view (`cockloft`, empty state).
- **Reached from:** Sidebar > Homes > `cockloft`.
- **Layout:** Three-column split view with `cockloft` highlighted in the sidebar and empty state in the middle pane.
- **Elements:** Centered grid icon, `"No Devices in cockloft"`, `"Try adding a HomeKit or Matter device."`, bottom `+` and `Filter` buttons.
- **Actions:** Add device, filter devices.
- **Shortcuts seen:** None.

## 04-add-device.png

- **Page:** Pick a Device (Add Device sheet).
- **Reached from:** Bottom-left `+` (`Add Device`) button.
- **Layout:** Centered modal sheet over dimmed main window. Top-right `Cancel` pill button and `Filter` circular icon button; `"Pick a Device"` title; HomeKit devices grouped by Home (`cockloft`) and Room (`Bathroom`, etc.) in a 5-column card grid.
- **Elements:** Device cards with category icon and name; `Cancel` and `Filter` controls.
- **Actions:** Select an existing HomeKit/Matter device to attach/edit its setup code, filter the list, or `Cancel` (`Esc`).
- **Shortcuts seen:** `Esc` to dismiss.

## 05-filter-menu.png

- **Page:** Filter popover/menu on All Accessories.
- **Reached from:** Bottom-right `Filter` circular button in the middle pane.
- **Layout:** Compact dark floating menu anchored above the `Filter` button.
- **Elements:** Radio/checkmark menu items: `All` (checked by default), `In Apple Home`, `Not in Apple Home`.
- **Actions:** Filter the accessories list by Apple Home membership.
- **Shortcuts seen:** `Esc` to dismiss.

## 06-settings.png

- **Page:** Settings window.
- **Reached from:** Menu bar > `HomePass` > `Settings…`.
- **Layout:** Standalone 400×632 window with grouped inset sections.
- **Elements:**
  - Purple gradient upsell banner: `"Try HomePass+ for free"` / `"Start an annual subscription to receive a free trial for three days."`
  - Pro-gated features group (with lock icons): `Custom Fields`, `Data Export`.
  - Support & feedback group: `Contact Developer`, `Rate HomePass`, `Share HomePass`.
  - `"More from Pearce Media"` promo card (`HomeCam`, etc.).
- **Actions:** Open subscription paywall, access locked features (if subscribed), contact/rate/share, view other apps.
- **Shortcuts seen:** `Cmd+W` to close.

## 07-about.png

- **Page:** About HomePass window.
- **Reached from:** Menu bar > `HomePass` > `About HomePass`.
- **Layout:** Compact centered window with app icon (purple rounded square with white house + QR/key glyph), `"HomePass"`, and `"Version 2.2.4 (385)"`.
- **Actions:** `Cmd+W` or close button to dismiss.

## 08-edit-device-sheet.png

- **Page:** Editing an existing discovered device (`Editing <Device Name>`).
- **Reached from:** Clicking a device card in `New Devices` or `Pick a Device`.
- **Layout:** Centered modal sheet with `Cancel` (top-left), title `"Editing <Device Name>"`, and `Save` (top-right).
- **Elements:**
  - Centered HomeKit setup code plaque (8-digit `0000 0000` + QR code) and purple `"Change Code"` button.
  - Grouped metadata card: `Manufacturer`, `Model`, `Serial Number`.
  - Additional section below the fold (`Notes`, etc.).
- **Actions:** Change/scan/enter HomeKit or Matter setup code, edit metadata/notes, `Save`, or `Cancel` (`Esc`).
- **Shortcuts seen:** `Esc` to cancel.

## 09-new-devices-light.png

- **Page:** New Devices in Light Mode.
- **Reached from:** macOS Appearance set to Light Mode while viewing `New Devices`.
- **Layout:** Light translucent sidebar, crisp white device cards on a soft light-gray background, dark primary text, subtle light-gray house watermark in the detail pane.

## 10-main-light.png

- **Page:** All Accessories in Light Mode.
- **Reached from:** macOS Appearance set to Light Mode while viewing `All Accessories`.
- **Layout:** Light sidebar with purple active pill (`All Accessories`) and purple focus ring, white middle pane, light-gray detail pane.

## 11-manual-add-device.png

- **Page:** Manually add a Device (`Editing New Accessory`).
- **Reached from:** `New Devices` > `"Manually add a Device"` button at the bottom of the list.
- **Layout:** Centered modal sheet with `Cancel`, `"Editing New Accessory"`, and `Save`.
- **Elements:**
  - Setup code plaque (`0000 0000` + QR code) and `"Change Code"` button.
  - Form card with dropdown pickers: `Home` (`Select a Home`), `Room` (`No Rooms Found`), `Category` (`No Category`).
- **Actions:** Set setup code, pick Home, Room, and Category, `Save`, or `Cancel`.

---

## Navigation Map

- **Sidebar (`Maintenance`)**
  - `New Devices` (badge: count of HomeKit/Matter devices without stored codes) → Room-grouped grid of unlinked devices + `"Manually add a Device"`
- **Sidebar (`Homes`)**
  - `<Home Name>` (e.g. `cockloft`) → Accessories filtered to that Home
- **Sidebar (`Devices`)**
  - `All Accessories` → All saved accessories (filterable via `Filter`: `All`, `In Apple Home`, `Not in Apple Home`)
- **Bottom-left `+` (`Add Device`)** → `"Pick a Device"` modal sheet → Clicking a device opens `"Editing <Device>"` sheet
- **Bottom-right `Filter`** → Filter menu (`All`, `In Apple Home`, `Not in Apple Home`)
- **Menu bar `HomePass`** → `About HomePass` window, `Settings…` window

## Command Map

| Menu | Item | Shortcut |
| --- | --- | --- |
| HomePass | About HomePass | — |
| HomePass | Settings… | — |
| HomePass | Hide HomePass | `Cmd+H` |
| HomePass | Hide Others | `Option+Cmd+H` |
| HomePass | Quit HomePass | `Cmd+Q` |
| HomePass | Quit and Keep Windows | `Option+Cmd+Q` |
| File | New Window | `Cmd+N` |
| File | Close | `Cmd+W` |
| File | Close All | `Option+Cmd+W` |
| File | Duplicate | `Shift+Cmd+S` |
| File | Move / Rename… / Export As… | — |
| Edit | Undo / Redo | `Cmd+Z` / `Shift+Cmd+Z` |
| Edit | Cut / Copy / Paste / Delete / Select All | `Cmd+X/C/V/A` |
| Edit | Paste and Match Style | `Option+Shift+Cmd+V` |
| Edit | Emoji & Symbols | `Ctrl+Cmd+Space` |
| View | Show Tab Bar | — |
| View | Show All Tabs | `Shift+Cmd+\` |
| View | Enter Full Screen | `Ctrl+Cmd+F` |
| Window | Minimize / Minimize All | `Cmd+M` / `Option+Cmd+M` |
| Window | Zoom / Zoom All | — |
| Window | Fill / Center | `Ctrl+Option+F` / `Ctrl+Option+C` |
| Window | Bring All to Front / Arrange in Front | — |
| Window | Show Previous / Next Tab | `Ctrl+Shift+Tab` / `Ctrl+Tab` |
| Help | HomePass Help | — |

## Data Model Guess

- **Home**: `id`, `name` (e.g. `cockloft`), `rooms: [Room]` (sourced from HomeKit `HMHomeManager` and/or local manual homes)
- **Room**: `id`, `name` (e.g. `Bathroom`, `Bedroom`, `Default Room`, `Entrance`), `homeId`
- **Accessory / Device**:
  - `id` (UUID / HomeKit `HMAccessory` identifier)
  - `name` (display name)
  - `homeId`, `roomId`
  - `category` (e.g. Light Bulb, Switch, Outlet, Sensor, TV, Bridge)
  - `protocol` (`HomeKit` | `Matter`)
  - `inAppleHome: Bool`
  - `setupCode: String?` (8-digit HomeKit code `XXXX-XXXX` or Matter pairing code/QR payload)
  - `manufacturer: String?`, `model: String?`, `serialNumber: String?`
  - `notes: String?`
  - `customFields: [String: String]`
