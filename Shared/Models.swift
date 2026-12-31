import Foundation
import SwiftData

enum BookStatus: String, CaseIterable, Codable, Identifiable {
    case reading, wantToRead, finished
    /// Given up on, with the place kept.
    case stopped
    var id: String { rawValue }
    var title: String {
        switch self {
        case .reading: "Reading now"
        case .wantToRead: "Up next"
        case .finished: "Finished"
        case .stopped: "Didn't finish"
        }
    }
}

enum BookFormat: String, CaseIterable, Codable, Identifiable {
    case print, audio
    var id: String { rawValue }
    var title: String { self == .print ? "Book" : "Audiobook" }
}

@Model
final class Book {
    var id: UUID = UUID()
    var title: String = ""
    var author: String = ""
    var totalPages: Int = 0
    var currentPage: Int = 0
    var colorRaw: Int = 0
    @Attribute(.externalStorage) var coverData: Data?
    var isbn: String?
    /// Imported books still waiting for their cover and page count.
    var needsDetails: Bool = false
    var statusRaw: String = BookStatus.reading.rawValue
    var addedAt: Date = Date()
    var finishedAt: Date?
    /// Earlier times this was finished, as seconds since 1970 with commas between.
    var pastFinishesRaw: String = ""
    /// When reading it again began. Anything logged before that belongs to an earlier read.
    var rereadFrom: Date?
    var targetDate: Date?
    /// Stars, from half a star to 5. Zero means not rated.
    var rating: Double = 0
    var review: String = ""
    var genreRaw: String = ""
    // Audiobooks keep their place as time into the recording, in seconds.
    var formatRaw: String = BookFormat.print.rawValue
    var audioLength: Int = 0
    var audioPosition: Int = 0
    var speed: Double = 1
    @Relationship(deleteRule: .nullify, inverse: \ReadingEntry.book) var entries: [ReadingEntry] = []

    init(title: String, author: String, totalPages: Int, currentPage: Int = 0,
         color: CoverColor, status: BookStatus = .reading) {
        self.title = title
        self.author = author
        self.totalPages = totalPages
        self.currentPage = currentPage
        self.colorRaw = color.rawValue
        self.statusRaw = status.rawValue
    }

    var status: BookStatus {
        get { BookStatus(rawValue: statusRaw) ?? .reading }
        set { statusRaw = newValue.rawValue }
    }
    var color: CoverColor {
        get { CoverColor(rawValue: colorRaw) ?? .tomato }
        set { colorRaw = newValue.rawValue }
    }
    var format: BookFormat {
        get { BookFormat(rawValue: formatRaw) ?? .print }
        set { formatRaw = newValue.rawValue }
    }
    var isAudio: Bool { format == .audio }
    var genre: Genre? {
        get { Genre(rawValue: genreRaw) }
        set { genreRaw = newValue?.rawValue ?? "" }
    }
    var progress: Double {
        let (done, total) = isAudio ? (audioPosition, audioLength) : (currentPage, totalPages)
        return total > 0 ? min(1, Double(done) / Double(total)) : 0
    }
    var pagesLeft: Int { max(0, totalPages - currentPage) }
    var audioLeft: Int { max(0, audioLength - audioPosition) }
    /// Minutes of listening still needed at the chosen speed.
    var minutesLeft: Int { Int((Double(audioLeft) / max(0.5, speed) / 60).rounded(.up)) }
    /// Thickness in pages. An audiobook counts an hour as 30 pages.
    var stackPages: Int { isAudio ? audioLength / 120 : totalPages }
    /// An imported book may not know how long it is yet.
    var placeText: String {
        if isAudio { return audioPosition.hoursMinutes + (audioLength > 0 ? " of \(audioLength.hoursMinutes)" : "") }
        return "Page \(currentPage)" + (totalPages > 0 ? " of \(totalPages)" : "")
    }

    var pastFinishes: [Date] {
        get { pastFinishesRaw.split(separator: ",").compactMap { Double($0) }.map { Date(timeIntervalSince1970: $0) } }
        set { pastFinishesRaw = newValue.sorted().map { String($0.timeIntervalSince1970) }.joined(separator: ",") }
    }
    /// Every time it was finished, oldest first.
    var finishes: [Date] {
        (pastFinishes + (status == .finished ? [finishedAt].compactMap { $0 } : [])).sorted()
    }

    /// Goes back to the start and keeps the date it was finished.
    func readAgain(from now: Date = Date()) {
        if status == .finished, let finishedAt { pastFinishes.append(finishedAt) }
        status = .reading
        finishedAt = nil
        rereadFrom = now
        currentPage = 0
        audioPosition = 0
    }

    /// Gives up on it. The place is kept in case you come back.
    func stop() {
        status = .stopped
        finishedAt = nil
        targetDate = nil
    }

    /// Whether an entry moved the place the book is at now, rather than one from an earlier read.
    func isAt(_ entry: ReadingEntry) -> Bool {
        entry.movesBook && rereadFrom.map { entry.addedAt >= $0 } ?? true
    }
}

@Model
final class ReadingEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    /// The day it counts for, kept as it was where you were, so travelling moves nothing.
    var dayKey: String = ""
    /// When it was logged, which is later than `date` for a backdated entry.
    var addedAt: Date = Date.distantPast
    var pages: Int = 0
    var seconds: Int = 0
    var note: String = ""
    var colorRaw: Int = 0
    var finishedBook: Bool = false
    var isAudio: Bool = false
    /// How far this entry moved an audiobook, in seconds of the recording.
    var audioAdvance: Int = 0
    /// Off for reading that is added later without moving the bookmark.
    var movesBook: Bool = true
    /// Whether the note is a quote from the book, and the page it is on.
    var isQuote: Bool = false
    var quotePage: Int = 0
    var book: Book?

    init(date: Date, pages: Int, seconds: Int, note: String = "", book: Book?) {
        self.date = date
        self.dayKey = Stats.dayKey(date, .current)
        self.addedAt = Date()
        self.pages = pages
        self.seconds = seconds
        self.note = note
        self.colorRaw = book?.colorRaw ?? 0
        self.isAudio = book?.isAudio ?? false
        self.book = book
    }

    var info: EntryInfo {
        EntryInfo(date: date, pages: pages, seconds: seconds, bookID: book?.id,
                  color: CoverColor(rawValue: book?.colorRaw ?? colorRaw) ?? .tomato, isAudio: isAudio, day: dayKey)
    }
    /// False for a note or quote on its own.
    var isReading: Bool { pages > 0 || seconds > 0 || audioAdvance > 0 }
}

extension ReadingEntry {
    /// Every entry with its book, loaded together instead of one book at a time.
    static var withBooks: FetchDescriptor<ReadingEntry> {
        var all = FetchDescriptor<ReadingEntry>()
        all.relationshipKeyPathsForPrefetching = [\.book]
        return all
    }
}

/// One time a book was finished. A book read twice has two.
struct Finish: Identifiable {
    var date: Date
    var book: Book
    var id: String { "\(book.id) \(date.timeIntervalSince1970)" }
}

extension Sequence where Element == Book {
    /// Every finish within a time, in order. Books without a finish date belong to no year.
    func finishes(in time: DateInterval) -> [Finish] {
        flatMap { book in book.finishes.map { Finish(date: $0, book: book) } }
            .filter { $0.date >= time.start && $0.date < time.end }
            .sorted { $0.date < $1.date }
    }

    /// Books finished in the year `date` is in, in the order they were finished.
    func finished(inYearOf date: Date, calendar: Calendar = .current) -> [Book] {
        calendar.dateInterval(of: .year, for: date).map { finishes(in: $0).map(\.book) } ?? []
    }

    /// Books finished since they were added. Your older reads belong on the shelf, but earn no pictures.
    func finishedHere(calendar: Calendar = .current) -> Int {
        filter { book in book.finishes.contains { $0 >= calendar.startOfDay(for: book.addedAt) } }.count
    }
}

/// Progress as e-readers give it, turned into pages and back.
enum Percent {
    /// The first page at which a book is that far along.
    static func page(_ percent: Int, of total: Int) -> Int { (min(100, max(0, percent)) * total + 99) / 100 }
    static func of(_ page: Int, _ total: Int) -> Int { total > 0 ? min(100, page * 100 / total) : 0 }
}
