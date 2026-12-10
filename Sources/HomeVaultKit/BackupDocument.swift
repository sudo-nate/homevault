import Foundation

/// The JSON written by Export and read by Import. Pure values in the library
/// so both paths and both test targets use exactly the same format.
public struct BackupDocument: Codable, Sendable, Equatable {
    public struct HomeRecord: Codable, Sendable, Equatable {
        public var uuid: UUID
        public var name: String
        public init(uuid: UUID, name: String) {
            self.uuid = uuid
            self.name = name
        }
    }

    public struct RoomRecord: Codable, Sendable, Equatable {
        public var uuid: UUID
        public var name: String
        public var homeUUID: UUID?
        public init(uuid: UUID, name: String, homeUUID: UUID?) {
            self.uuid = uuid
            self.name = name
            self.homeUUID = homeUUID
        }
    }

    public struct AccessoryRecord: Codable, Sendable, Equatable {
        public var uuid: UUID
        public var name: String
        public var createdAt: Date
        public var homeUUID: UUID?
        public var roomUUID: UUID?
        public var category: String
        public var protocolRaw: String
        public var inAppleHome: Bool
        public var setupCode: String
        public var manufacturer: String
        public var model: String
        public var serialNumber: String
        public var notes: String
        public var customFields: [String: String]

        public init(uuid: UUID, name: String, createdAt: Date, homeUUID: UUID?, roomUUID: UUID?,
                    category: String, protocolRaw: String, inAppleHome: Bool, setupCode: String,
                    manufacturer: String, model: String, serialNumber: String, notes: String,
                    customFields: [String: String]) {
            self.uuid = uuid
            self.name = name
            self.createdAt = createdAt
            self.homeUUID = homeUUID
            self.roomUUID = roomUUID
            self.category = category
            self.protocolRaw = protocolRaw
            self.inAppleHome = inAppleHome
            self.setupCode = setupCode
            self.manufacturer = manufacturer
            self.model = model
            self.serialNumber = serialNumber
            self.notes = notes
            self.customFields = customFields
        }
    }

    public var version = 1
    public var exportedAt: Date
    public var homes: [HomeRecord]
    public var rooms: [RoomRecord]
    public var accessories: [AccessoryRecord]

    public init(exportedAt: Date, homes: [HomeRecord], rooms: [RoomRecord], accessories: [AccessoryRecord]) {
        self.exportedAt = exportedAt
        self.homes = homes
        self.rooms = rooms
        self.accessories = accessories
    }
}

/// Decides what an import may add. Every decision is made by stable uuid,
/// never by name, so renaming an accessory does not create a duplicate.
public enum BackupImporter {
    public static func missingAccessories(in document: BackupDocument,
                                          existingUUIDs: Set<UUID>) -> [BackupDocument.AccessoryRecord] {
        document.accessories.filter { !existingUUIDs.contains($0.uuid) }
    }

    public static func missingHomes(in document: BackupDocument,
                                    existingUUIDs: Set<UUID>) -> [BackupDocument.HomeRecord] {
        document.homes.filter { !existingUUIDs.contains($0.uuid) }
    }

    public static func missingRooms(in document: BackupDocument,
                                    existingUUIDs: Set<UUID>) -> [BackupDocument.RoomRecord] {
        document.rooms.filter { !existingUUIDs.contains($0.uuid) }
    }
}

public enum BackupExporter {
    public static func encode(_ document: BackupDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    public static func decode(_ data: Data) throws -> BackupDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupDocument.self, from: data)
    }

    @discardableResult
    public static func write(_ document: BackupDocument, to url: URL) throws -> Data {
        let data = try encode(document)
        try data.write(to: url, options: .atomic)
        return data
    }
}
