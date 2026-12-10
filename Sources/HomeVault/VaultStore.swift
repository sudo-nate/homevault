import AppKit
import Foundation
import HomeVaultKit
import SwiftData

/// All document operations: fetch, insert, edit, delete, undo, backup.
/// It knows SwiftData but nothing about views, selection, or dialogs, so the
/// UI, the menu commands, Settings, and the self-test share one interface.
@MainActor
final class VaultStore {
    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Fetch

    func allHomes() -> [Home] {
        (try? context.fetch(FetchDescriptor<Home>(sortBy: [SortDescriptor(\.name)]))) ?? []
    }

    func allRooms() -> [Room] {
        (try? context.fetch(FetchDescriptor<Room>())) ?? []
    }

    func allAccessories() -> [Accessory] {
        (try? context.fetch(FetchDescriptor<Accessory>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
    }

    func accessory(_ uuid: UUID?) -> Accessory? {
        guard let uuid else { return nil }
        let predicate = #Predicate<Accessory> { $0.uuid == uuid }
        return try? context.fetch(FetchDescriptor(predicate: predicate)).first
    }

    func home(_ uuid: UUID?) -> Home? {
        guard let uuid else { return nil }
        let predicate = #Predicate<Home> { $0.uuid == uuid }
        return try? context.fetch(FetchDescriptor(predicate: predicate)).first
    }

    func rooms(in home: Home?) -> [Room] {
        guard let homeUUID = home?.uuid else { return [] }
        let predicate = #Predicate<Room> { $0.homeUUID == homeUUID }
        return (try? context.fetch(FetchDescriptor(predicate: predicate))) ?? []
    }

    // MARK: - Insert and edit

    @discardableResult
    func createHome(named name: String) -> Home {
        let home = Home(name: ItemTitle.clean(name))
        context.insert(home)
        try? context.save()
        return home
    }

    @discardableResult
    func createRoom(named name: String, in home: Home) -> Room {
        let room = Room(name: ItemTitle.clean(name), homeUUID: home.uuid)
        context.insert(room)
        try? context.save()
        return room
    }

    @discardableResult
    func saveNew(_ draft: AccessoryDraft) -> UUID {
        let accessory = Accessory(name: ItemTitle.clean(draft.name))
        apply(draft, to: accessory)
        context.insert(accessory)
        try? context.save()
        return accessory.uuid
    }

    func update(_ uuid: UUID, with draft: AccessoryDraft) {
        guard let accessory = accessory(uuid) else { return }
        accessory.name = ItemTitle.clean(draft.name)
        apply(draft, to: accessory)
        try? context.save()
    }

    /// Removes an accessory and hands back what is needed to put it back.
    /// Undo is registered by the caller, which also owns the UI selection.
    @discardableResult
    func delete(_ uuid: UUID) -> AccessoryBackup? {
        guard let accessory = accessory(uuid) else { return nil }
        let backup = AccessoryBackup(accessory)
        context.delete(accessory)
        try? context.save()
        return backup
    }

    /// Puts a deleted accessory back with its original id and metadata.
    func restore(_ backup: AccessoryBackup) {
        let accessory = Accessory(name: backup.name)
        accessory.uuid = backup.uuid
        accessory.createdAt = backup.createdAt
        accessory.homeUUID = backup.homeUUID
        accessory.roomUUID = backup.roomUUID
        accessory.category = backup.category
        accessory.protocolRaw = backup.protocolRaw
        accessory.inAppleHome = backup.inAppleHome
        accessory.setupCode = backup.setupCode
        accessory.manufacturer = backup.manufacturer
        accessory.model = backup.model
        accessory.serialNumber = backup.serialNumber
        accessory.notes = backup.notes
        accessory.customFields = backup.customFields
        context.insert(accessory)
        try? context.save()
    }

    /// Brings discovered Apple Home accessories into the vault as Accessories
    /// with no Setup Code. Stable uuids make re-running discovery harmless.
    @discardableResult
    func importDiscovered(_ devices: [DiscoveredDevice], resolveHome: (String?) -> Home?,
                          resolveRoom: (Home, String?) -> Room?) -> Int {
        let existing = Set(allAccessories().map(\.uuid))
        var added = 0
        for device in devices where !existing.contains(device.uuid) {
            let accessory = Accessory(name: ItemTitle.clean(device.name))
            accessory.uuid = device.uuid
            accessory.category = device.category.rawValue
            accessory.protocolRaw = PairingProtocol.homeKit.rawValue
            accessory.setupCode = ""
            if let home = resolveHome(device.homeName) {
                accessory.homeUUID = home.uuid
                accessory.roomUUID = resolveRoom(home, device.roomName)?.uuid
            }
            context.insert(accessory)
            added += 1
        }
        if added > 0 { try? context.save() }
        return added
    }

    func clearCustomField(named name: String) {
        for accessory in allAccessories() where accessory.customFields[name] != nil {
            accessory.customFields[name] = nil
        }
        try? context.save()
    }

    // MARK: - Backup

    /// A snapshot of the whole vault in the export format.
    func backupDocument() -> BackupDocument {
        BackupDocument(
            exportedAt: Date.now,
            homes: allHomes().map { .init(uuid: $0.uuid, name: $0.name) },
            rooms: allRooms().map { .init(uuid: $0.uuid, name: $0.name, homeUUID: $0.homeUUID) },
            accessories: allAccessories().map { accessory in
                .init(uuid: accessory.uuid, name: accessory.name, createdAt: accessory.createdAt,
                      homeUUID: accessory.homeUUID, roomUUID: accessory.roomUUID,
                      category: accessory.category, protocolRaw: accessory.protocolRaw,
                      inAppleHome: accessory.inAppleHome, setupCode: accessory.setupCode,
                      manufacturer: accessory.manufacturer, model: accessory.model,
                      serialNumber: accessory.serialNumber, notes: accessory.notes,
                      customFields: accessory.customFields)
            }
        )
    }

    /// Restores only records whose stable uuid is not in the store yet.
    @discardableResult
    func importBackup(_ document: BackupDocument) -> Int {
        var homeIDs = Set(allHomes().map(\.uuid))
        var roomIDs = Set(allRooms().map(\.uuid))
        var accessoryIDs = Set(allAccessories().map(\.uuid))

        for record in BackupImporter.missingHomes(in: document, existingUUIDs: homeIDs) {
            let home = Home(name: record.name)
            home.uuid = record.uuid
            context.insert(home)
            homeIDs.insert(record.uuid)
        }
        for record in BackupImporter.missingRooms(in: document, existingUUIDs: roomIDs) {
            let room = Room(name: record.name, homeUUID: record.homeUUID)
            room.uuid = record.uuid
            context.insert(room)
            roomIDs.insert(record.uuid)
        }
        let added = BackupImporter.missingAccessories(in: document, existingUUIDs: accessoryIDs)
        for record in added {
            let accessory = Accessory(name: record.name)
            accessory.uuid = record.uuid
            accessory.createdAt = record.createdAt
            accessory.homeUUID = record.homeUUID
            accessory.roomUUID = record.roomUUID
            accessory.category = record.category
            accessory.protocolRaw = record.protocolRaw
            accessory.inAppleHome = record.inAppleHome
            accessory.setupCode = record.setupCode
            accessory.manufacturer = record.manufacturer
            accessory.model = record.model
            accessory.serialNumber = record.serialNumber
            accessory.notes = record.notes
            accessory.customFields = record.customFields
            context.insert(accessory)
            accessoryIDs.insert(record.uuid)
        }
        try? context.save()
        return added.count
    }

    private func apply(_ draft: AccessoryDraft, to accessory: Accessory) {
        accessory.homeUUID = draft.homeUUID
        accessory.roomUUID = draft.roomUUID
        accessory.category = draft.category.rawValue
        accessory.protocolRaw = draft.pairingProtocol.rawValue
        accessory.inAppleHome = draft.inAppleHome
        accessory.setupCode = SetupCodeParser.parse(draft.setupCode)?.value ?? draft.setupCode
        accessory.manufacturer = draft.manufacturer
        accessory.model = draft.model
        accessory.serialNumber = draft.serialNumber
        accessory.notes = draft.notes
        accessory.customFields = draft.customFields
    }
}
