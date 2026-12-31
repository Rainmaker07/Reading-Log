import Foundation
import Security

/// Where the sealed profiles are kept, and who tells the others.
protocol TogetherTransport: Sendable {
    /// Who you are to the server. Only you can change what is filed under it.
    func member() async throws -> String
    func save(_ data: Data, member: String, room: String, push: String?) async throws
    func fetch(room: String) async throws -> [(member: String, data: Data)]
    func delete(member: String, room: String) async throws
    func notify(room: String, kind: String, to: String?, name: String) async
}

enum TogetherSetup {
    private static func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
    static var project: String { value("FirebaseProject") }
    static var apiKey: String { value("FirebaseKey") }
    static var pushURL: URL? { value("PushURL").hasPrefix("https://") ? URL(string: value("PushURL")) : nil }
}

enum TogetherError: Error { case server(Int) }

/// Firestore and anonymous sign-in, spoken to directly. See server/firestore.rules.
actor FirebaseTransport: TogetherTransport {
    private struct Sign { var token: String; var member: String; var until: Date }
    private var sign: Sign?

    private func signedIn() async throws -> Sign {
        if let sign, sign.until > Date() { return sign }
        let key = TogetherSetup.apiKey
        let reply: [String: Any]
        if let refresh = Keychain.read("together.refresh") {
            var request = URLRequest(url: URL(string: "https://securetoken.googleapis.com/v1/token?key=\(key)")!)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data("grant_type=refresh_token&refresh_token=\(refresh)".utf8)
            reply = try await send(request)
        } else {
            var request = URLRequest(url: URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(key)")!)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["returnSecureToken": true])
            reply = try await send(request)
        }
        guard let token = (reply["id_token"] ?? reply["idToken"]) as? String,
              let member = (reply["user_id"] ?? reply["localId"]) as? String,
              let refresh = (reply["refresh_token"] ?? reply["refreshToken"]) as? String else { throw TogetherError.server(0) }
        // The keychain outlives the app, so reinstalling doesn't make a second you.
        Keychain.write(refresh, for: "together.refresh")
        let new = Sign(token: token, member: member, until: Date().addingTimeInterval(50 * 60))
        sign = new
        return new
    }

    private func send(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw TogetherError.server(status) }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    private func request(_ path: String, method: String = "GET") async throws -> URLRequest {
        let token = try await signedIn().token
        let base = "https://firestore.googleapis.com/v1/projects/\(TogetherSetup.project)/databases/(default)/documents/"
        var request = URLRequest(url: URL(string: base + path)!, timeoutInterval: 20)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    func member() async throws -> String { try await signedIn().member }

    func save(_ data: Data, member: String, room: String, push: String?) async throws {
        var fields: [String: Any] = ["sealed": ["bytesValue": data.base64EncodedString()]]
        if let push {
            fields["push"] = ["stringValue": push]
            fields["platform"] = ["stringValue": "ios"]
        }
        var request = try await request("rooms/\(room)/members/\(member)", method: "PATCH")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["fields": fields])
        _ = try await send(request)
    }

    func fetch(room: String) async throws -> [(member: String, data: Data)] {
        let reply = try await send(try await request("rooms/\(room)/members?pageSize=50"))
        return (reply["documents"] as? [[String: Any]] ?? []).compactMap { document in
            guard let name = document["name"] as? String, let fields = document["fields"] as? [String: Any],
                  let sealed = (fields["sealed"] as? [String: Any])?["bytesValue"] as? String,
                  let data = Data(base64Encoded: sealed) else { return nil }
            return (String(name.split(separator: "/").last ?? ""), data)
        }
    }

    func delete(member: String, room: String) async throws {
        _ = try await send(try await request("rooms/\(room)/members/\(member)", method: "DELETE"))
    }

    /// A notification that doesn't get through is not worth a fuss.
    func notify(room: String, kind: String, to: String?, name: String) async {
        guard let url = TogetherSetup.pushURL, let token = try? await signedIn().token else { return }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        var body = ["room": room, "kind": kind]
        body["to"] = to
        body["name"] = name
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await URLSession.shared.data(for: request)
    }
}

enum Keychain {
    private static func query(_ name: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.rainmaker07.readinglog",
         kSecAttrAccount as String: name]
    }

    static func read(_ name: String) -> String? {
        var query = query(name)
        query[kSecReturnData as String] = true
        var found: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func write(_ value: String, for name: String) {
        SecItemDelete(query(name) as CFDictionary)
        var item = query(name)
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }
}
