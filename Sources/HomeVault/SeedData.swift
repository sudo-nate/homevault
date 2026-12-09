import Foundation
import SwiftData

/// Sample data for snapshots: APP_SEED=1 with APP_STORE in /tmp fills an empty
/// store with realistic items (short and long titles, starred and not).
/// Replace these with your app's own types. Seed only what a person can
/// create in the app, or the snapshots show features no one can use.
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
        let samples: [(String, Bool)] = [
            ("Bedroom Light", true),
            ("Onvis Motion Sensor", true),
            ("Bathroom Submarine Lamp", true),
            ("Living Room Canopy Outlet", false),
            ("Entrance Floor Lamp", true),
            ("Kitchen Nook Smart Plug", false),
        ]
        for (index, sample) in samples.enumerated() {
            let accessory = Accessory(name: sample.0)
            accessory.inAppleHome = sample.1
            accessory.createdAt = Date.now.addingTimeInterval(Double(-index) * 3_600)
            context.insert(accessory)
        }
        try? context.save()
    }
}
