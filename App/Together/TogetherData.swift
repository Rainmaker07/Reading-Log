import CryptoKit
import Foundation

/// What one person lets the others in their group see.
struct Profile: Codable, Equatable, Identifiable {
    struct Layer: Codable, Equatable { var color: Int; var top: Double }
    struct Goal: Codable, Equatable { var name: String; var done: Int; var total: Int; var color: Int }
    /// A page goal for the whole group. The one set last wins.
    struct Shared: Codable, Equatable { var pages: Int; var week: String; var setAt: Date }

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
    var challenges: [Goal]?
    var shared: Shared?
    /// Pages this week, only while there is a shared goal.
    var weekPages: Int?
    /// Who was cheered on, and on which day.
    var cheers: [String: String] = [:]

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
