import Foundation
import UIKit

struct FoundBook: Identifiable, Hashable {
    var id: String
    var title: String
    var author: String
    var pages: Int
    var year: Int?
    var coverID: Int?
    /// A cover kept somewhere else than Open Library.
    var imageURL: URL?
    /// The length of an audiobook, or zero for a printed book.
    var audioMinutes = 0
    var genre: Genre?
    var source = "Open Library"
    /// The language's English name, where the catalogue says.
    var language: String?

    var isAudio: Bool { audioMinutes > 0 }
    var coverURL: URL? { coverID.flatMap { OpenLibrary.coverURL($0, "M") } ?? imageURL }
    var hasCover: Bool { coverURL != nil }
}

/// The language search results come in. English unless you choose another.
enum SearchLanguage: String, CaseIterable, Identifiable {
    case english = "en", german = "de", french = "fr", spanish = "es", italian = "it", dutch = "nl"
    case portuguese = "pt", swedish = "sv", danish = "da", norwegian = "no", any = ""

    static let key = "searchLanguage"
    static var current: SearchLanguage { UserDefaults.standard.string(forKey: key).flatMap(SearchLanguage.init) ?? .english }

    var id: String { rawValue }
    var title: String { self == .any ? "Any language" : String(describing: self).capitalized }
    /// What Open Library calls it.
    var libraryCode: String? {
        switch self {
        case .english: "eng"
        case .german: "ger"
        case .french: "fre"
        case .spanish: "spa"
        case .italian: "ita"
        case .dutch: "dut"
        case .portuguese: "por"
        case .swedish: "swe"
        case .danish: "dan"
        case .norwegian: "nor"
        case .any: nil
        }
    }

    /// Leaves out books known to be in another language.
    func filter(_ books: [FoundBook]) -> [FoundBook] {
        self == .any ? books : books.filter { $0.language.map { $0.lowercased() == String(describing: self) } ?? true }
    }
}

/// Book details from Open Library, a free catalogue that needs no account.
enum OpenLibrary {
    private struct Reply: Decodable { var docs: [Doc] }
    private struct Doc: Decodable {
        var key: String
        var title: String?
        var author_name: [String]?
        var number_of_pages_median: Int?
        var first_publish_year: Int?
        var cover_i: Int?
        var subject: [String]?
    }

    /// The bare ISBN if the text is one, with or without dashes.
    static func isbn(_ text: String) -> String? {
        let bare = text.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        let digits = bare.hasSuffix("X") ? bare.dropLast() : bare[...]
        guard digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        if bare.count == 13, digits.count == 13, isBookBarcode(bare) { return bare }
        return bare.count == 10 ? bare : nil
    }

    /// Book barcodes start with 978 or 979. Others on a cover are prices or shop codes.
    static func isBookBarcode(_ code: String) -> Bool {
        code.count == 13 && (code.hasPrefix("978") || code.hasPrefix("979"))
    }

    static func search(_ text: String, language: SearchLanguage = .any) async throws -> [FoundBook] {
        // An ISBN names one edition, whatever its language.
        let words = language.libraryCode.flatMap { text.hasPrefix("isbn:") ? nil : "\(text) language:\($0)" } ?? text
        var parts = URLComponents(string: "https://openlibrary.org/search.json")!
        parts.queryItems = [
            URLQueryItem(name: "q", value: words),
            URLQueryItem(name: "limit", value: "20"),
            URLQueryItem(name: "fields", value: "key,title,author_name,number_of_pages_median,first_publish_year,cover_i,subject"),
        ]
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: parts.url!, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> [FoundBook] {
        try JSONDecoder().decode(Reply.self, from: data).docs.map {
            FoundBook(id: $0.key, title: $0.title ?? "Untitled", author: $0.author_name?.first ?? "",
                      pages: $0.number_of_pages_median ?? 0, year: $0.first_publish_year, coverID: $0.cover_i,
                      genre: Genre.guess($0.subject ?? []))
        }
    }

    static func coverURL(_ id: Int, _ size: String) -> URL? {
        URL(string: "https://covers.openlibrary.org/b/id/\(id)-\(size).jpg")
    }

    /// Covers of a book's editions, the best known first.
    static func covers(title: String, author: String) async throws -> [Int] {
        let found = Array(try await search("\(title) \(author)").prefix(5))
        guard let first = found.first, let url = URL(string: "https://openlibrary.org\(first.id)/editions.json?limit=100") else { return [] }
        var ids = found.compactMap(\.coverID)
        // Without its editions there are still the covers from the search.
        if let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15)) { ids += editionCovers(data) }
        var seen: Set<Int> = []
        return Array(ids.filter { seen.insert($0).inserted }.prefix(60))
    }

    static func editionCovers(_ data: Data) -> [Int] {
        struct Editions: Decodable {
            struct Edition: Decodable { var covers: [Int?]? }
            var entries: [Edition]
        }
        // Missing covers are listed as -1.
        return ((try? JSONDecoder().decode(Editions.self, from: data))?.entries ?? []).compactMap { $0.covers?.first ?? nil }.filter { $0 > 0 }
    }

    static func cover(for book: FoundBook) async -> Data? {
        if let id = book.coverID, let data = await cover(id: id) { return data }
        guard let url = book.imageURL else { return nil }
        return await picture(at: url)
    }

    static func cover(id: Int) async -> Data? {
        guard let url = coverURL(id, "L") else { return nil }
        return await picture(at: url)
    }

    static func picture(at url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200, UIImage(data: data) != nil else { return nil }
        return data
    }

    /// The palette colour closest to the cover's most vivid tones.
    static func color(of data: Data) -> CoverColor? {
        guard let image = UIImage(data: data)?.cgImage else { return nil }
        let side = 16
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let drawn = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var sum = (0.0, 0.0, 0.0), weight = 0.0
        for i in stride(from: 0, to: side * side * 4, by: 4) {
            let r = Double(drawn[i]) / 255, g = Double(drawn[i + 1]) / 255, b = Double(drawn[i + 2]) / 255
            let vivid = max(r, g, b) - min(r, g, b)
            let w = vivid * vivid + 0.001
            sum.0 += r * w; sum.1 += g * w; sum.2 += b * w; weight += w
        }
        return CoverColor.nearest(red: sum.0 / weight, green: sum.1 / weight, blue: sum.2 / weight)
    }
}
