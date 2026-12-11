# Glossary

| Term | Means | Not |
| --- | --- | --- |
| Accessory | A saved HomeKit or Matter device with its setup code and metadata | item, entry, gadget |
| Setup Code | The 8-digit HomeKit code (`XXXX-XXXX`) or Matter pairing code and its QR representation | PIN, password, token |
| Home | A named location containing rooms and accessories (e.g. `cockloft`) | house, workspace, group |
| Room | A named space inside a Home | folder, zone, section |
| New Devices | Discovered HomeKit/Matter devices in Apple Home that do not yet have a saved Setup Code | inbox, pending, unconfigured |
| Add Accessory | Open the sheet to pick a discovered device or create a new Accessory manually | create, insert |
| Change Code | Edit or scan the Setup Code on an Accessory | update PIN, replace QR |
| Filter | Narrow the visible list (`All`, `In Apple Home`, `Not in Apple Home`) | sort, view |
| Custom Fields | User-defined key/value metadata pairs attached to an Accessory | attributes, tags |
| Home Assistant | The local hub HomeVault reads live devices, areas, and entities from | Apple Home, cloud service |
| Home Access | The app's connection to Home Assistant that lists live devices | HomeKit permission, pairing access |
| Enable Home Access | The inline state shown in New Devices when Home Assistant is not connected | allow, authorize, connect |
| Test Connection | Checks the Home Assistant host and token in Settings and reports what came back | ping, health check |
| Camera Access | macOS permission to use the camera to read a QR setup code | scanner permission, video access |
| Scan with Camera | Read a QR setup code with the camera instead of typing it | scan code, capture code |
