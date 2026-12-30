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
            var skipped: Set<UUID> = []
            while skipped.count < 3, let book = next(in: context, skipping: skipped) {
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
                    if cover == nil, book.modelContext != nil, book.coverData == nil, let match = found.first(where: { $0.hasCover }) {
                        cover = await OpenLibrary.cover(for: match)
                    }
                    // It may have been deleted in the meantime.
                    if book.modelContext != nil, !book.isDeleted {
                        apply((recording.map { [$0] } ?? []) + found, cover: cover, to: book)
                        guard ReadingActions.save(context) else { return }
                    }
                } catch { skipped.insert(id) }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static func next(in context: ModelContext, skipping skipped: Set<UUID>) -> Book? {
        let waiting = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.needsDetails }, sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return try? context.fetch(waiting).first { !skipped.contains($0.id) }
    }

    private static func search(_ book: Book) async throws -> [FoundBook] {
        let words = "\(book.title) \(book.author)"
        if let isbn = book.isbn {
            let found = try await Catalogue.search("isbn:\(isbn)")
            if !found.isEmpty { return found }
        }
        return try await Catalogue.search(words)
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
