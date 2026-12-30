import Foundation
import SwiftData

/// Finds covers and page counts for imported books, one a second so Open Library isn't flooded.
/// It carries on the next time the app opens if it was interrupted.
@MainActor
enum BookDetails {
    private static var isRunning = false

    static func fill(in context: ModelContext) {
        guard !isRunning, !Demo.isOn else { return }
        isRunning = true
        Task {
            defer { isRunning = false }
            // Books that couldn't be looked up wait until the app opens again.
            var failed = 0
            var later: Set<UUID> = []
            while failed < 3, let book = next(in: context, skipping: later) {
                let id = book.id
                do {
                    let found = try await search(book)
                    var cover: Data?
                    var recording: FoundBook?
                    if book.modelContext != nil, book.isAudio, book.audioLength == 0 {
                        recording = await match(book)
                    }
                    if book.modelContext != nil, book.coverData == nil, let recording {
                        cover = await OpenLibrary.cover(for: recording)
                    }
                    // Another edition's cover may work where the first doesn't.
                    for url in found.covers.prefix(4) where cover == nil && book.modelContext != nil && book.coverData == nil {
                        cover = await OpenLibrary.picture(at: url)
                    }
                    // It may have been deleted in the meantime.
                    if book.modelContext != nil, !book.isDeleted {
                        apply((recording.map { [$0] } ?? []) + found.books, cover: cover, to: book)
                        // Google turns requests away when it has had too many, so ask again another time.
                        if book.coverData == nil && found.wasRefused {
                            book.needsDetails = true
                            later.insert(id)
                        }
                        guard ReadingActions.save(context) else { return }
                    }
                } catch {
                    failed += 1
                    later.insert(id)
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Looks for every book without a cover again.
    static func findCovers(in context: ModelContext) -> Int {
        let books = ((try? context.fetch(FetchDescriptor<Book>())) ?? []).filter { $0.coverData == nil }
        for book in books { book.needsDetails = true }
        guard ReadingActions.save(context) else { return 0 }
        fill(in: context)
        return books.count
    }

    private static func next(in context: ModelContext, skipping skipped: Set<UUID>) -> Book? {
        let waiting = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.needsDetails }, sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return try? context.fetch(waiting).first { !skipped.contains($0.id) }
    }

    private struct Found {
        var books: [FoundBook]
        /// Pictures to try, Google's first.
        var covers: [URL]
        var wasRefused: Bool
    }

    /// The edition with the book's ISBN, then any with its title and author. An edition
    /// often has no cover of its own, so the second search is not only for books without an ISBN.
    private static func search(_ book: Book) async throws -> Found {
        let title = plainTitle(book.title)
        let surname = book.author.split(separator: " ").last.map(String.init) ?? ""
        var google: [FoundBook] = [], open: [FoundBook] = [], wasRefused = false
        do {
            if let isbn = book.isbn { google = try await GoogleBooks.search("isbn:\(isbn)") }
            if !google.contains(where: \.hasCover) {
                let words = "intitle:\"\(title)\"" + (surname.isEmpty ? "" : " inauthor:\"\(surname)\"")
                google += try await GoogleBooks.search(words).filter { matches($0, title: book.title, author: book.author) }
            }
        } catch { wasRefused = true }
        do {
            if let isbn = book.isbn { open = try await OpenLibrary.search("isbn:\(isbn)") }
            if !open.contains(where: \.hasCover) {
                open += try await OpenLibrary.search("\(title) \(book.author)").filter { matches($0, title: book.title, author: book.author) }
            }
        } catch {
            if google.isEmpty { throw error }
        }
        let covers = google.compactMap(\.imageURL) + open.compactMap { $0.coverID.flatMap { OpenLibrary.coverURL($0, "L") } }
        return Found(books: google + open, covers: covers, wasRefused: wasRefused)
    }

    /// Goodreads adds the series, as in "Dune (Dune, #1)", which finds nothing.
    static func plainTitle(_ title: String) -> String {
        let bare = title.replacingOccurrences(of: #"\s*\([^()]*#[^()]*\)\s*$"#, with: "", options: .regularExpression)
        return String(bare.prefix { $0 != ":" }).replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespaces)
    }

    /// The recording of an imported audiobook, only if the title and author agree.
    private static func match(_ book: Book) async -> FoundBook? {
        let found = (try? await Audible.search("\(book.title) \(book.author)")) ?? []
        return found.first { matches($0, title: book.title, author: book.author) }
    }

    static func matches(_ found: FoundBook, title: String, author: String) -> Bool {
        func plain(_ text: String) -> String {
            // Series and subtitles are written differently everywhere.
            String(text.lowercased().prefix { $0 != ":" && $0 != "(" }).filter { $0.isLetter || $0.isNumber }
        }
        let surname = author.split(separator: " ").last.map(String.init) ?? ""
        return !plain(title).isEmpty && plain(found.title) == plain(title)
            && (surname.isEmpty || found.author.localizedCaseInsensitiveContains(surname))
    }

    static func apply(_ found: [FoundBook], cover: Data?, to book: Book) {
        book.needsDetails = false
        if book.genre == nil { book.genre = found.compactMap(\.genre).first }
        if book.isAudio, book.audioLength == 0, let minutes = found.first(where: { $0.isAudio })?.audioMinutes {
            book.audioLength = minutes * 60
            if book.status == .finished { book.audioPosition = book.audioLength }
        }
        if !book.isAudio, book.totalPages == 0, let pages = found.first(where: { $0.pages > 0 })?.pages {
            book.totalPages = pages
            if book.status == .finished { book.currentPage = pages }
        }
        if book.coverData == nil, let cover {
            book.coverData = cover
            if let color = OpenLibrary.color(of: cover) { book.color = color }
        }
    }
}
