import Foundation

/// A second catalogue, asked when Open Library has nothing. It needs a key,
/// which is added when the app is built for TestFlight.
enum GoogleBooks {
    private struct Reply: Decodable { var items: [Item]? }
    private struct Item: Decodable {
        var id: String
        var volumeInfo: Info
    }
    private struct Info: Decodable {
        var title: String?
        var authors: [String]?
        var publishedDate: String?
        var pageCount: Int?
        var imageLinks: Links?
        var categories: [String]?
    }
    private struct Links: Decodable { var thumbnail: String? }

    static func request(_ text: String, key: String, bundleID: String?) -> URLRequest {
        var parts = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")!
        parts.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "maxResults", value: "20")]
        if !key.isEmpty { parts.queryItems?.append(URLQueryItem(name: "key", value: key)) }
        var request = URLRequest(url: parts.url!, timeoutInterval: 15)
        // Lets the key be limited to this app.
        if let bundleID { request.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier") }
        return request
    }

    static func search(_ text: String) async throws -> [FoundBook] {
        let key = Bundle.main.object(forInfoDictionaryKey: "GoogleBooksKey") as? String ?? ""
        let (data, response) = try await URLSession.shared.data(for: request(text, key: key, bundleID: Bundle.main.bundleIdentifier))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> [FoundBook] {
        try (JSONDecoder().decode(Reply.self, from: data).items ?? []).map { item in
            let info = item.volumeInfo
            // Covers are listed as http, with a drawn page corner.
            let cover = info.imageLinks?.thumbnail?
                .replacingOccurrences(of: "http://", with: "https://")
                .replacingOccurrences(of: "&edge=curl", with: "")
            return FoundBook(id: "google:" + item.id, title: info.title ?? "Untitled", author: info.authors?.first ?? "",
                             pages: info.pageCount ?? 0, year: info.publishedDate.flatMap { Int($0.prefix(4)) },
                             imageURL: cover.flatMap(URL.init(string:)),
                             genre: Genre.guess(info.categories ?? []), source: "Google Books")
        }
    }
}

/// Open Library first, and Google Books for what it doesn't have.
enum Catalogue {
    static func search(_ text: String,
                       first: (String) async throws -> [FoundBook] = OpenLibrary.search,
                       second: (String) async throws -> [FoundBook] = GoogleBooks.search) async throws -> [FoundBook] {
        do {
            let found = try await first(text)
            guard found.isEmpty else { return found }
            // Nothing found is still an answer, so a problem at Google stays quiet.
            return (try? await second(text)) ?? []
        } catch {
            guard let found = try? await second(text), !found.isEmpty else { throw error }
            return found
        }
    }
}
