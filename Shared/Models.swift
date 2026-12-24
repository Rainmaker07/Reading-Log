import Foundation
import SwiftData

enum BookStatus: String, CaseIterable, Codable, Identifiable {
    case reading, wantToRead, finished
    var id: String { rawValue }
    var title: String {
        switch self {
        case .reading: "Reading now"
        case .wantToRead: "Up next"
        case .finished: "Finished"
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
    var statusRaw: String = BookStatus.reading.rawValue
    var addedAt: Date = Date()
    var finishedAt: Date?
    var targetDate: Date?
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
    var placeText: String {
        isAudio ? "\(audioPosition.hoursMinutes) of \(audioLength.hoursMinutes)" : "Page \(currentPage) of \(totalPages)"
    }
}

@Model
final class ReadingEntry {
    var id: UUID = UUID()
    var date: Date = Date()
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
    var book: Book?

    init(date: Date, pages: Int, seconds: Int, note: String = "", book: Book?) {
        self.date = date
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
                  color: CoverColor(rawValue: book?.colorRaw ?? colorRaw) ?? .tomato, isAudio: isAudio)
    }
}

extension ReadingEntry {
    /// Every entry with its book, loaded together instead of one book at a time.
    static var withBooks: FetchDescriptor<ReadingEntry> {
        var all = FetchDescriptor<ReadingEntry>()
        all.relationshipKeyPathsForPrefetching = [\.book]
        return all
    }
}

extension Sequence where Element == Book {
    /// Books finished in the year `date` is in, in the order they were finished.
    func finished(inYearOf date: Date, calendar: Calendar = .current) -> [Book] {
        guard let year = calendar.dateInterval(of: .year, for: date) else { return [] }
        return compactMap { book -> (Date, Book)? in
            guard book.status == .finished, let day = book.finishedAt, day >= year.start, day < year.end else { return nil }
            return (day, book)
        }
        .sorted { (a: (Date, Book), b: (Date, Book)) in a.0 < b.0 }
        .map { $0.1 }
    }
}
