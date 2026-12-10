import Foundation
import Testing
@testable import HomeVaultKit

@Test("A backup round-trips every record and metadata field")
func backupRoundTrip() throws {
    let homeID = UUID()
    let roomID = UUID()
    let accessoryID = UUID()
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let document = BackupDocument(
        exportedAt: date,
        homes: [.init(uuid: homeID, name: "cockloft")],
        rooms: [.init(uuid: roomID, name: "Bathroom", homeUUID: homeID)],
        accessories: [.init(uuid: accessoryID, name: "onvis Motion Sensor", createdAt: date,
                           homeUUID: homeID, roomUUID: roomID, category: "Sensor",
                           protocolRaw: "HomeKit", inAppleHome: true, setupCode: "1234-5678",
                           manufacturer: "Onvis", model: "SMS1", serialNumber: "CPOV012221002395",
                           notes: "Replaced after the battery died.", customFields: ["Warranty": "2027"])])
    let data = try BackupExporter.encode(document)
    let decoded = try BackupExporter.decode(data)
    #expect(decoded == document)
    #expect(decoded.accessories.first?.setupCode == "1234-5678")
    #expect(decoded.accessories.first?.customFields == ["Warranty": "2027"])
}

@Test("Exported JSON contains human-readable keys and codes")
func exportedJSONIsReadable() throws {
    let document = BackupDocument(exportedAt: Date(timeIntervalSince1970: 0),
                                  homes: [], rooms: [],
                                  accessories: [.init(uuid: UUID(), name: "A", createdAt: Date(timeIntervalSince1970: 0),
                                                     homeUUID: nil, roomUUID: nil, category: "No Category",
                                                     protocolRaw: "HomeKit", inAppleHome: false,
                                                     setupCode: "1234-5678", manufacturer: "", model: "",
                                                     serialNumber: "", notes: "", customFields: [:])])
    let json = String(decoding: try BackupExporter.encode(document), as: UTF8.self)
    #expect(json.contains("\"accessories\""))
    #expect(json.contains("\"setupCode\" : \"1234-5678\""))
    #expect(json.contains("\"homes\""))
    #expect(json.contains("\"rooms\""))
}

@Test("Import skips accessories that already exist by uuid")
func importSkipsDuplicates() {
    let existing = UUID()
    let new = UUID()
    let accessory = { (id: UUID, name: String) in
        BackupDocument.AccessoryRecord(uuid: id, name: name, createdAt: Date(timeIntervalSince1970: 0),
                                       homeUUID: nil, roomUUID: nil, category: "No Category",
                                       protocolRaw: "HomeKit", inAppleHome: true, setupCode: "1234-5678",
                                       manufacturer: "", model: "", serialNumber: "", notes: "", customFields: [:])
    }
    let document = BackupDocument(exportedAt: Date(timeIntervalSince1970: 0), homes: [], rooms: [],
                                  accessories: [accessory(existing, "Old"), accessory(new, "New")])
    let missing = BackupImporter.missingAccessories(in: document, existingUUIDs: [existing])
    #expect(missing.map(\.name) == ["New"])
}

@Test("A write lands atomic bytes on disk")
func writesAFile() throws {
    let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("HomeVault-export-test.json")
    try? FileManager.default.removeItem(at: url)
    let document = BackupDocument(exportedAt: Date(timeIntervalSince1970: 0), homes: [], rooms: [], accessories: [])
    let data = try BackupExporter.write(document, to: url)
    #expect(try Data(contentsOf: url) == data)
    try? FileManager.default.removeItem(at: url)
}
