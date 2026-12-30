import CloudKit
import Foundation

/// Where the sealed profiles are kept.
protocol TogetherTransport: Sendable {
    func save(_ data: Data, name: String, room: String) async throws
    func fetch(room: String) async throws -> [Data]
    func delete(name: String) async throws
}

/// Apple's public database. Everyone's record is sealed, and only its maker can change it.
/// Needs a record type "Profile" with "room" (text, queryable) and "sealed" (bytes).
struct CloudTransport: TogetherTransport {
    private var database: CKDatabase { CKContainer(identifier: "iCloud.com.rainmaker07.readinglog").publicCloudDatabase }

    func save(_ data: Data, name: String, room: String) async throws {
        let record = CKRecord(recordType: "Profile", recordID: CKRecord.ID(recordName: name))
        record["room"] = room
        record["sealed"] = data
        let (saved, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
        for result in saved.values { _ = try result.get() }
    }

    func fetch(room: String) async throws -> [Data] {
        let query = CKQuery(recordType: "Profile", predicate: NSPredicate(format: "room == %@", room))
        let (found, _) = try await database.records(matching: query, resultsLimit: 50)
        return found.compactMap { try? $0.1.get()["sealed"] as? Data }
    }

    func delete(name: String) async throws {
        _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: name))
    }
}
