import Foundation

/// Audiobooks, from Audible's catalogue with Audnexus behind it. Neither needs a
/// key, and neither is promised to stay, so a failure here is never the end of a search.
enum Audible {
    private struct Named: Decodable { var name: String }
    private struct Reply: Decodable { var products: [Product] }
    private struct Product: Decodable {
        struct Ladder: Decodable { var ladder: [Named] }
        var asin: String
        var title: String?
        var authors: [Named]?
        var runtime_length_min: Int?
        var product_images: [String: String]?
        var release_date: String?
        var category_ladders: [Ladder]?
        var language: String?
    }
    private struct NexusBook: Decodable {
        var asin: String
        var title: String?
        var authors: [Named]?
        var runtimeLengthMin: Int?
        var image: String?
        var releaseDate: String?
        var genres: [Named]?
        var language: String?

        private enum Key: String, CodingKey { case asin, title, authors, runtimeLengthMin, image, releaseDate, genres, language }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            asin = try c.decode(String.self, forKey: .asin)
            title = try? c.decode(String.self, forKey: .title)
            authors = try? c.decode([Named].self, forKey: .authors)
            // Some records give the length as text.
            runtimeLengthMin = (try? c.decode(Int.self, forKey: .runtimeLengthMin))
                ?? (try? c.decode(String.self, forKey: .runtimeLengthMin)).flatMap { Int($0) }
            image = try? c.decode(String.self, forKey: .image)
            releaseDate = try? c.decode(String.self, forKey: .releaseDate)
            genres = try? c.decode([Named].self, forKey: .genres)
            language = try? c.decode(String.self, forKey: .language)
        }
    }

    static func search(_ text: String) async throws -> [FoundBook] {
        do {
            var parts = URLComponents(string: "https://api.audible.com/1.0/catalog/products")!
            parts.queryItems = [
                URLQueryItem(name: "keywords", value: text), URLQueryItem(name: "num_results", value: "10"),
                URLQueryItem(name: "products_sort_by", value: "Relevance"), URLQueryItem(name: "image_sizes", value: "500"),
                URLQueryItem(name: "response_groups", value: "product_desc,contributors,media,product_attrs,category_ladders"),
            ]
            let found = try decode(try await fetch(parts.url!))
            if !found.isEmpty { return found }
        } catch is CancellationError {
            throw CancellationError()
        } catch {}
        var parts = URLComponents(string: "https://api.audnex.us/books/search")!
        parts.queryItems = [URLQueryItem(name: "q", value: text)]
        return try decodeNexus(try await fetch(parts.url!))
    }

    private static func fetch(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    static func decode(_ data: Data) throws -> [FoundBook] {
        try JSONDecoder().decode(Reply.self, from: data).products.compactMap {
            found($0.asin, $0.title, $0.authors, $0.runtime_length_min, $0.product_images?["500"], $0.release_date,
                  ($0.category_ladders ?? []).flatMap { $0.ladder.map(\.name) }, $0.language)
        }
    }

    static func decodeNexus(_ data: Data) throws -> [FoundBook] {
        try JSONDecoder().decode([NexusBook].self, from: data).compactMap {
            found($0.asin, $0.title, $0.authors, $0.runtimeLengthMin, $0.image, $0.releaseDate, ($0.genres ?? []).map(\.name), $0.language)
        }
    }

    /// Without a length it is not an audiobook that can be tracked.
    private static func found(_ asin: String, _ title: String?, _ authors: [Named]?, _ minutes: Int?, _ image: String?,
                              _ released: String?, _ genres: [String], _ language: String?) -> FoundBook? {
        guard let title, let minutes, minutes > 0 else { return nil }
        return FoundBook(id: "audible:" + asin, title: title, author: authors?.first?.name ?? "", pages: 0,
                         year: released.flatMap { Int($0.prefix(4)) }, imageURL: image.flatMap(URL.init(string:)),
                         audioMinutes: minutes, genre: Genre.guess(genres), source: "Audible", language: language)
    }
}
