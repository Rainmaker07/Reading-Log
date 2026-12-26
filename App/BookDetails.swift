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
                    if book.modelContext != nil, book.coverData == nil, let match = found.first(where: { $0.coverID != nil }) {
                        cover = await OpenLibrary.cover(for: match)
                    }
                    // It may have been deleted in the meantime.
                    if book.modelContext != nil, !book.isDeleted {
                        apply(found, cover: cover, to: book)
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
            let found = try await OpenLibrary.search("isbn:\(isbn)")
            if !found.isEmpty { return found }
        }
        return try await OpenLibrary.search(words)
    }

    static func apply(_ found: [FoundBook], cover: Data?, to book: Book) {
        book.needsDetails = false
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
