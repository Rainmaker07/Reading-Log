import Foundation
import SwiftData

/// Everything in the log as one file. Fields can be added later, as missing ones get their usual value.
struct Backup: Codable, Equatable {
    struct BookCopy: Codable, Equatable {
        var id: UUID
        var title: String
        var author: String
        var totalPages: Int
        var currentPage: Int
        var color: Int
        var cover: Data?
        var isbn: String?
        var status: String
        var addedAt: Date
        var finishedAt: Date?
        var pastFinishes: [Date]?
        var rereadFrom: Date?
        var targetDate: Date?
        var rating: Double?
        var review: String?
        var format: String
        var audioLength: Int
        var audioPosition: Int
        var speed: Double
        var genre: String?
    }

    struct EntryCopy: Codable, Equatable {
        var id: UUID
        var bookID: UUID?
        var date: Date
        var day: String
        var addedAt: Date
        var pages: Int
        var seconds: Int
        var note: String
        var color: Int
        var finishedBook: Bool
        var isAudio: Bool
        var audioAdvance: Int
        var movesBook: Bool?
        var isQuote: Bool?
        var quotePage: Int?
    }

    enum Problem: LocalizedError {
        case notABackup, tooNew, notSaved
        var errorDescription: String? {
            switch self {
            case .notABackup: "This file is not a Reading Log backup."
            case .tooNew: "This backup comes from a newer version of Reading Log. Update the app, then try again."
            case .notSaved: "The backup couldn't be saved on your iPhone, so your log is as it was."
            }
        }
    }

    static let version = 1
    var app = "Reading Log"
    var version = Self.version
    var madeAt: Date
    var settings: ReadingSettings
    var books: [BookCopy]
    var entries: [EntryCopy]

    @MainActor
    init(from context: ModelContext, settings: ReadingSettings, now: Date = Date()) throws {
        madeAt = now
        self.settings = settings
        books = try context.fetch(FetchDescriptor<Book>(sortBy: [SortDescriptor(\.addedAt)])).map { b in
            BookCopy(id: b.id, title: b.title, author: b.author, totalPages: b.totalPages, currentPage: b.currentPage, color: b.colorRaw,
                     cover: b.coverData, isbn: b.isbn, status: b.statusRaw, addedAt: b.addedAt, finishedAt: b.finishedAt,
                     pastFinishes: b.pastFinishes, rereadFrom: b.rereadFrom, targetDate: b.targetDate, rating: b.rating, review: b.review,
                     format: b.formatRaw, audioLength: b.audioLength, audioPosition: b.audioPosition, speed: b.speed,
                     genre: b.genreRaw)
        }
        entries = try context.fetch(ReadingEntry.withBooks).sorted { $0.date < $1.date }.map { e in
            EntryCopy(id: e.id, bookID: e.book?.id, date: e.date, day: e.dayKey, addedAt: e.addedAt, pages: e.pages, seconds: e.seconds,
                      note: e.note, color: e.colorRaw, finishedBook: e.finishedBook, isAudio: e.isAudio, audioAdvance: e.audioAdvance,
                      movesBook: e.movesBook, isQuote: e.isQuote, quotePage: e.quotePage)
        }
    }

    init(_ data: Data) throws {
        struct Label: Decodable { var app: String; var version: Int }
        guard let label = try? JSONDecoder().decode(Label.self, from: data), label.app == "Reading Log" else { throw Problem.notABackup }
        guard label.version <= Self.version else { throw Problem.tooNew }
        do { self = try JSONDecoder().decode(Backup.self, from: data) } catch { throw Problem.notABackup }
    }

    func data() throws -> Data { try JSONEncoder().encode(self) }

    /// Puts this in place of everything in the log, or changes nothing if that fails.
    @MainActor
    func restore(in context: ModelContext, settings store: SettingsStore) throws {
        for entry in try context.fetch(FetchDescriptor<ReadingEntry>()) { context.delete(entry) }
        for book in try context.fetch(FetchDescriptor<Book>()) { context.delete(book) }
        var known: [UUID: Book] = [:]
        for b in books {
            let book = Book(title: b.title, author: b.author, totalPages: b.totalPages, currentPage: b.currentPage,
                            color: CoverColor(rawValue: b.color) ?? .tomato, status: BookStatus(rawValue: b.status) ?? .reading)
            book.id = b.id
            book.coverData = b.cover
            book.isbn = b.isbn
            book.addedAt = b.addedAt
            book.finishedAt = b.finishedAt
            book.pastFinishes = b.pastFinishes ?? []
            book.rereadFrom = b.rereadFrom
            book.targetDate = b.targetDate
            book.rating = b.rating ?? 0
            book.review = b.review ?? ""
            book.formatRaw = b.format
            book.audioLength = b.audioLength
            book.audioPosition = b.audioPosition
            book.speed = b.speed
            book.genreRaw = b.genre ?? ""
            context.insert(book)
            known[b.id] = book
        }
        for e in entries {
            let entry = ReadingEntry(date: e.date, pages: e.pages, seconds: e.seconds, note: e.note, book: e.bookID.flatMap { known[$0] })
            entry.id = e.id
            entry.dayKey = e.day
            entry.addedAt = e.addedAt
            entry.colorRaw = e.color
            entry.finishedBook = e.finishedBook
            entry.isAudio = e.isAudio
            entry.audioAdvance = e.audioAdvance
            entry.movesBook = e.movesBook ?? true
            entry.isQuote = e.isQuote ?? false
            entry.quotePage = e.quotePage ?? 0
            context.insert(entry)
        }
        guard ReadingActions.save(context) else { throw Problem.notSaved }
        store.value = settings
    }
}
