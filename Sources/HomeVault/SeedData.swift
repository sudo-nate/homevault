import Foundation
import HomeVaultKit
import SwiftData

/// Sample data for snapshots: APP_SEED=1 with APP_STORE in /tmp fills an empty
/// store with the same kind of data a person can add in the app.
@MainActor
enum SeedData {
    static func insertIfRequested(into model: AppModel) {
        guard ProcessInfo.processInfo.environment["APP_SEED"] == "1" else { return }
        guard Store.isOverridden else {
            print("APP_SEED ignored: APP_STORE must be a file in /tmp")
            return
        }
        let context = model.container.mainContext
        guard ((try? context.fetchCount(FetchDescriptor<Accessory>())) ?? 0) == 0 else { return }
        model.customFieldNames = ["Purchase Date", "Warranty"]

        let home = Home(name: "cockloft")
        context.insert(home)
        // An empty Home so snapshots show the "No Devices in <Home>" state.
        context.insert(Home(name: "Studio"))
        let roomNames = ["Bathroom", "Bedroom", "Entrance", "Kitchen", "Living Room"]
        var rooms: [String: Room] = [:]
        for name in roomNames {
            let room = Room(name: name, homeUUID: home.uuid)
            context.insert(room)
            rooms[name] = room
        }

        let samples: [(String, String, AccessoryCategory, String, String, String, String, Bool)] = [
            ("VIZIO TV", "Bathroom", .tv, "1234-5678", "VIZIO", "V505", "VIZ001", true),
            ("onvis Motion Sensor", "Bathroom", .sensor, "2345-6789", "Onvis", "SMS1", "CPOV012221002395", true),
            ("Bathroom Submarine Lamp", "Bathroom", .lightBulb, "3456-7890", "Nanoleaf", "A19", "NL-BATH-01", true),
            ("Bathroom Pager", "Bathroom", .wallSwitch, "4567-8901", "Eve", "Energy", "EVE-BATH-7", false),
            ("switchbot br-temp", "Bathroom", .bridge, "", "SwitchBot", "Hub2", "SB-HUB-2", true),
            ("Bedroom Light", "Bedroom", .lightBulb, "5678-9012", "Philips Hue", "Hue Color", "HUE-BED-1", true),
            ("A1", "Bedroom", .lightBulb, "6789-0123", "IKEA", "TRADFRI", "IKEA-A1", true),
            ("Entrance Floor Lamp", "Entrance", .light, "7890-1234", "LIFX", "Mini", "LIFX-ENT-2", true),
            ("Front Door Lock", "Entrance", .lock, "MT:SAMPLECODE12", "Nuki", "Smart Lock 3", "NK-LOCK-9", false),
            ("Kitchen Nook Smart Plug", "Kitchen", .outlet, "8901-2345", "Meross", "MSS310", "MRS-KIT-4", false),
            ("Coffee Machine", "Kitchen", .outlet, "", "Homebridge", "Switch", "HB-COFFEE", true),
            ("Living Room Canopy Outlet", "Living Room", .outlet, "9012-3456", "Eve", "Energy", "EVE-LR-3", false),
            ("Media Console Thermostat", "Living Room", .thermostat, "0123-4567", "Ecobee", "Smart", "ECO-LR-1", true),
            ("Hallway Camera", "Living Room", .camera, "MT:HALLWAYCAM001", "Arlo", "Pro 5", "ALO-CAM-2", false),
        ]
        for (index, sample) in samples.enumerated() {
            let accessory = Accessory(name: sample.0)
            accessory.homeUUID = home.uuid
            accessory.roomUUID = rooms[sample.1]?.uuid
            accessory.category = sample.2.rawValue
            accessory.setupCode = sample.3
            accessory.manufacturer = sample.4
            accessory.model = sample.5
            accessory.serialNumber = sample.6
            accessory.inAppleHome = sample.7
            accessory.notes = index == 1 ? "Replaced after the battery died." : ""
            if index == 1 { accessory.customFields["Warranty"] = "2027-11-04" }
            accessory.createdAt = Date.now.addingTimeInterval(Double(-index) * 3_600)
            context.insert(accessory)
        }
        try? context.save()
    }
}
