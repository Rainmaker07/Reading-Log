import CryptoKit
import Foundation

/// What one person lets the others in their group see. New fields are optional,
/// so that an older app and a newer one can share a group.
struct Profile: Codable, Equatable, Identifiable {
    struct Layer: Codable, Equatable { var color: Int; var top: Double }
    struct Goal: Codable, Equatable { var name: String; var done: Int; var total: Int; var color: Int }
    /// A page goal for the whole group. The one set last wins.
    struct Shared: Codable, Equatable { var pages: Int; var week: String; var setAt: Date }

    /// Something worth telling the group: a book finished or started, or a long streak.
    struct Event: Codable, Equatable, Identifiable {
        enum Kind: String, Codable { case finished, started, streak, recommends }
        var id: String
        var kind: Kind
        var date: Date
        var title = ""
        var author = ""
        var color = 0
        var rating: Double?
        var days: Int?
        /// Who a recommendation is for.
        var to: String?
        var text: String?
        /// A small copy of the book's cover.
        var cover: Data?
        var audio: Bool?
    }

    struct Comment: Codable, Equatable, Identifiable {
        var id = UUID().uuidString
        /// The key of the event it answers.
        var on: String
        var text: String
        var date: Date
    }

    /// A book read at the same time as someone else.
    struct Buddy: Codable, Equatable, Identifiable {
        var id = UUID().uuidString
        var title: String
        var author: String
        var pages: Int
        var color: Int
        var started: Date
        /// How long you give yourselves. Zero means no rush.
        var weeks: Int
        /// Notes and answers stay hidden until you have read that far.
        var strict: Bool
        var cover: Data?
        var audio: Bool?
    }

    struct Note: Codable, Equatable, Identifiable {
        var id = UUID().uuidString
        /// How far into the book it was written, from 0 to 1.
        var at: Double
        var text: String
        var quote = ""
        var date: Date
    }

    /// Where one person is with a buddy read.
    struct Read: Codable, Equatable {
        var percent = 0.0
        var notes: [Note] = []
        var guess = ""
        /// By checkpoint: "25", "50", "75" or "100".
        var feelings: [String: String] = [:]
        var favourites: [String: String] = [:]
        var rating = 0.0
        var isWaiting = false
    }

    var member: String
    var name: String
    var updated: Date
    /// The day that today's numbers belong to.
    var day: String
    var companion: String?
    var layers: [Layer]?
    var total: Int?
    var goal: Int?
    var unit: String?
    var streak: Int?
    var bookTitle: String?
    var bookAuthor: String?
    var bookAudio: Bool?
    var challenges: [Goal]?
    var shared: Shared?
    /// Pages this week, only while there is a shared goal.
    var weekPages: Int?
    /// Who was cheered on, and on which day.
    var cheers: [String: String] = [:]

    var color: Int?
    var bookPercent: Double?
    /// A very small copy of the current book's cover.
    var bookCover: Data?
    var events: [Event]?
    /// Emoji by event key.
    var reactions: [String: String]?
    var comments: [Comment]?
    /// Who was nudged, and when.
    var nudges: [String: Date]?
    var buddies: [Buddy]?
    var reads: [String: Read]?
    /// The recent days with any reading.
    var days: [String]?
    var monthPages: Int?
    /// When the running timer started, adjusted for pauses.
    var timerStart: Date?

    var id: String { member }
}

/// A group is nothing but a secret code. It names the group and locks what is
/// written to it, so only people you gave the code to can read anything.
struct GroupCode: Equatable {
    let text: String

    init() {
        let key = SymmetricKey(size: .bits256)
        text = key.withUnsafeBytes { Data($0) }.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// Takes the code however it was pasted, alone or inside the invite message.
    init?(_ pasted: String) {
        let words = pasted.split { !($0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")) }
        guard let found = words.first(where: { $0.count == 43 && GroupCode.data(String($0))?.count == 32 }) else { return nil }
        text = String(found)
    }

    private static func data(_ text: String) -> Data? {
        let plain = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        return Data(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4))
    }

    private var key: SymmetricKey { SymmetricKey(data: GroupCode.data(text) ?? Data()) }

    /// What the group is filed under, which gives nothing of the code away.
    var room: String {
        SHA256.hash(data: Data(("room " + text).utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    func seal(_ profile: Profile) throws -> Data {
        guard let sealed = try AES.GCM.seal(JSONEncoder().encode(profile), using: key).combined else { throw CocoaError(.coderInvalidValue) }
        return sealed
    }

    func open(_ data: Data) -> Profile? {
        guard let box = try? AES.GCM.SealedBox(combined: data), let plain = try? AES.GCM.open(box, using: key) else { return nil }
        return try? JSONDecoder().decode(Profile.self, from: plain)
    }
}
