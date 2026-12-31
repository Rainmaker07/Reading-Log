import Foundation
import SwiftData

/// Books from a Goodreads or StoryGraph export.
struct BookImport: Equatable {
    struct Item: Equatable {
        var title: String
        var author: String
        var isbn: String?
        var pages = 0
        var isAudio = false
        var status = BookStatus.finished
        /// Every time it was finished, oldest first. Empty when the file doesn't say.
        var finishes: [Date] = []
        var addedAt: Date?
        var rating = 0.0
        var review = ""

    }

    /// Knows the books it has been given, so that no book is taken twice. The two
    /// sites write series, subtitles, initials and editions differently.
    struct Shelf {
        private var isbns: Set<String> = []
        private var titles: Set<String> = []
        /// The titles of books with a subtitle, without it.
        private var short: Set<String> = []

        /// False if the book was there already.
        @discardableResult
        mutating func add(_ title: String, _ author: String, isbn: String?) -> Bool {
            // Goodreads adds the series, as in "Dune (Dune, #1)".
            let name = title.replacingOccurrences(of: #"\s*\([^()]*#[^()]*\)\s*$"#, with: "", options: .regularExpression)
            let main = String(name.prefix { $0 != ":" })
            let by = Self.plain(author)
            let full = Self.plain(name) + "|" + by, start = Self.plain(main) + "|" + by
            // A subtitle may be missing on one side, but two different ones are two books.
            let hasSubtitle = main != name
            let isKnown = isbn.map(isbns.contains) == true || titles.contains(full) || short.contains(full)
                || (hasSubtitle && titles.contains(start))
            if let isbn { isbns.insert(isbn) }
            titles.insert(full)
            if hasSubtitle { short.insert(start) }
            return !isKnown
        }

        /// Only the letters and numbers, so spacing, punctuation and accents don't count.
        private static func plain(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "and")
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .filter { $0.isLetter || $0.isNumber }
        }
    }

    enum Problem: LocalizedError {
        case unknownFile
        var errorDescription: String? { "This doesn't look like an export from Goodreads or StoryGraph." }
    }

    var source: String
    var items: [Item]

    init(_ text: String, calendar: Calendar = .current) throws {
        let table = CSV(text)
        if table.columns.contains("exclusive shelf") { self.init(source: "Goodreads", table, calendar, Self.goodreads) }
        else if table.columns.contains("read status") { self.init(source: "StoryGraph", table, calendar, Self.storyGraph) }
        else { throw Problem.unknownFile }
    }

    private init(source: String, _ table: CSV, _ calendar: Calendar, _ read: ([String: String], Calendar) -> Item) {
        self.source = source
        var seen = Shelf(), items: [Item] = []
        for row in table.rows where !(row["title"] ?? "").isEmpty {
            var item = read(row, calendar)
            // A date on a book that was given up on is not a finish.
            if item.status == .stopped { item.finishes = [] }
            if seen.add(item.title, item.author, isbn: item.isbn) { items.append(item) }
        }
        self.items = items
    }

    private static func goodreads(_ row: [String: String], _ calendar: Calendar) -> Item {
        let finished = date(row["date read"], calendar)
        let status: BookStatus
        switch row["exclusive shelf"] ?? "" {
        case "read": status = .finished
        case "currently-reading": status = .reading
        case "to-read": status = .wantToRead
        case let shelf where isGivenUp(shelf): status = .stopped
        default: status = finished == nil ? .wantToRead : .finished
        }
        let binding = (row["binding"] ?? "").lowercased()
        return Item(title: clean(row["title"]), author: clean(row["author"]), isbn: isbn(row["isbn13"]) ?? isbn(row["isbn"]),
                    pages: Int(row["number of pages"] ?? "") ?? 0, isAudio: binding.contains("audi"), status: status,
                    finishes: [finished].compactMap { $0 }, addedAt: date(row["date added"], calendar),
                    rating: rating(row["my rating"]), review: plain(row["my review"]))
    }

    /// People name their own shelves on Goodreads.
    private static func isGivenUp(_ shelf: String) -> Bool {
        ["not-finish", "unfinished", "dnf", "abandon", "gave-up"].contains { shelf.contains($0) }
    }

    private static func storyGraph(_ row: [String: String], _ calendar: Calendar) -> Item {
        let status: BookStatus
        switch row["read status"] ?? "" {
        case "read": status = .finished
        case "currently-reading": status = .reading
        case "did-not-finish": status = .stopped
        default: status = .wantToRead
        }
        // Each read is "start-end" or just the end, with commas between reads.
        var finishes = (row["dates read"] ?? "").split(separator: ",")
            .compactMap { $0.split(separator: "-").last }.compactMap { date(String($0), calendar) }.sorted()
        if finishes.isEmpty, let last = date(row["last date read"], calendar) { finishes = [last] }
        return Item(title: clean(row["title"]), author: clean(row["authors"]?.split(separator: ",").first.map(String.init)), isbn: isbn(row["isbn/uid"]),
                    isAudio: (row["format"] ?? "").lowercased().contains("audio"), status: status, finishes: finishes,
                    addedAt: date(row["date added"], calendar), rating: rating(row["star rating"]), review: plain(row["review"]))
    }

    private static func clean(_ text: String?) -> String {
        (text ?? "").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    /// Goodreads writes numbers as ="0141439580" so spreadsheets leave them alone.
    private static func isbn(_ text: String?) -> String? {
        OpenLibrary.isbn((text ?? "").filter { $0 != "=" && $0 != "\"" })
    }

    private static func rating(_ text: String?) -> Double { min(5, max(0, Double(text ?? "") ?? 0)) }

    /// Reviews come with a little HTML.
    private static func plain(_ text: String?) -> String {
        var text = (text ?? "").replacingOccurrences(of: #"<br\s*/?>|</(p|div)>"#, with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (code, letter) in [("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: code, with: letter)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Reads 2024/03/09 and 2024-03-09, at noon. A date may stop after the year or month.
    static func date(_ text: String?, _ calendar: Calendar) -> Date? {
        let parts = (text ?? "").trimmingCharacters(in: .whitespaces).split { "/-".contains($0) }.map { Int($0) }
        guard (1...3).contains(parts.count), !parts.contains(nil), let year = parts[0], (1000...9999).contains(year) else { return nil }
        let month = parts.count > 1 ? parts[1]! : 1, day = parts.count > 2 ? parts[2]! : 1
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
}

extension BookImport {
    /// The books that are not in the library yet.
    @MainActor
    func new(in context: ModelContext) -> [Item] {
        var mine = Shelf()
        for book in (try? context.fetch(FetchDescriptor<Book>())) ?? [] { mine.add(book.title, book.author, isbn: book.isbn) }
        return items.filter { mine.add($0.title, $0.author, isbn: $0.isbn) }
    }

    /// Adds them, newest first in the file's own order. Covers and missing page counts follow later.
    @MainActor
    static func add(_ items: [Item], to context: ModelContext, now: Date = Date()) -> Bool {
        let sorted = items.sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
        for (i, item) in sorted.enumerated() {
            let book = Book(title: item.title, author: item.author, totalPages: item.isAudio ? 0 : min(20_000, item.pages),
                            color: CoverColor.allCases[i % CoverColor.allCases.count], status: item.status)
            book.format = item.isAudio ? .audio : .print
            book.isbn = item.isbn
            book.rating = item.rating
            book.review = item.review
            // Added now, so older reads don't earn pictures.
            book.addedAt = now.addingTimeInterval(Double(-i) / 1000)
            var finishes = Array(Set(item.finishes)).sorted()
            if item.status == .finished {
                book.currentPage = book.totalPages
                book.finishedAt = finishes.popLast()
            }
            book.pastFinishes = finishes
            if !finishes.isEmpty { book.rereadFrom = finishes.last }
            book.needsDetails = true
            context.insert(book)
        }
        return ReadingActions.save(context)
    }
}
