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
    var progress: Double {
        totalPages > 0 ? min(1, Double(currentPage) / Double(totalPages)) : 0
    }
    var pagesLeft: Int { max(0, totalPages - currentPage) }
}

@Model
final class ReadingEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var pages: Int = 0
    var seconds: Int = 0
    var note: String = ""
    var colorRaw: Int = 0
    var finishedBook: Bool = false
    var book: Book?

    init(date: Date, pages: Int, seconds: Int, note: String = "", book: Book?) {
        self.date = date
        self.pages = pages
        self.seconds = seconds
        self.note = note
        self.colorRaw = book?.colorRaw ?? 0
        self.book = book
    }

    var info: EntryInfo {
        EntryInfo(date: date, pages: pages, seconds: seconds, bookID: book?.id,
                  color: CoverColor(rawValue: book?.colorRaw ?? colorRaw) ?? .tomato)
    }
}
