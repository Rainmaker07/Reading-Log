import Foundation

/// The catalogue whose books are shown first. It needs a key, which is added
/// when the app is built for TestFlight.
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

    static func request(_ text: String, key: String, bundleID: String?, language: SearchLanguage = .any) -> URLRequest {
        var parts = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")!
        parts.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "maxResults", value: "20")]
        // An ISBN names one edition, whatever its language.
        if language != .any, !text.hasPrefix("isbn:") { parts.queryItems?.append(URLQueryItem(name: "langRestrict", value: language.rawValue)) }
        if !key.isEmpty { parts.queryItems?.append(URLQueryItem(name: "key", value: key)) }
        var request = URLRequest(url: parts.url!, timeoutInterval: 15)
        // Lets the key be limited to this app.
        if let bundleID { request.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier") }
        return request
    }

    static func search(_ text: String, language: SearchLanguage = .any) async throws -> [FoundBook] {
        let key = Bundle.main.object(forInfoDictionaryKey: "GoogleBooksKey") as? String ?? ""
        let (data, response) = try await URLSession.shared.data(for: request(text, key: key, bundleID: Bundle.main.bundleIdentifier, language: language))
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

/// Google Books and Open Library together. Google's books come first, and each is
/// filled in from the other where one knows more.
enum Catalogue {
    static func search(_ text: String, in language: SearchLanguage) async throws -> [FoundBook] {
        try await search(text, first: { try await GoogleBooks.search($0, language: language) },
                         second: { try await OpenLibrary.search($0, language: language) })
    }

    static func search(_ text: String,
                       first: @escaping @Sendable (String) async throws -> [FoundBook] = { try await GoogleBooks.search($0) },
                       second: @escaping @Sendable (String) async throws -> [FoundBook] = { try await OpenLibrary.search($0) }) async throws -> [FoundBook] {
        async let asked = first(text)
        async let also = second(text)
        // Google may be over its daily limit, which is not worth mentioning.
        let google = (try? await asked) ?? []
        var open: [FoundBook] = []
        do {
            open = try await also
        } catch {
            // Nothing found is only an answer if a catalogue could be reached.
            if google.isEmpty { throw error }
        }
        return merge(google + open)
    }

    /// One row for each book, keeping the place of the first and whatever the others add.
    static func merge(_ found: [FoundBook]) -> [FoundBook] {
        var books: [FoundBook] = [], places: [String: Int] = [:]
        for book in found {
            let key = key(book)
            guard let i = places[key] else {
                places[key] = books.count
                books.append(book)
                continue
            }
            // Open Library keeps larger covers, and the year a book first came out.
            if books[i].coverID == nil { books[i].coverID = book.coverID }
            if books[i].imageURL == nil { books[i].imageURL = book.imageURL }
            if books[i].pages == 0 { books[i].pages = book.pages }
            if books[i].genre == nil { books[i].genre = book.genre }
            if let year = book.year { books[i].year = min(year, books[i].year ?? year) }
        }
        return books
    }

    /// The title without a subtitle or series, and the author's last name.
    private static func key(_ book: FoundBook) -> String {
        func plain(_ text: some StringProtocol) -> String {
            text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }
        }
        let title = book.title.prefix { $0 != ":" && $0 != "(" }
        return plain(title) + "|" + plain(book.author.split(separator: " ").last ?? "")
    }
}
