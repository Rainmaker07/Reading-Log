import Foundation
import SwiftData

struct BookDraft: Identifiable, Equatable {
    struct PastRead: Identifiable, Equatable {
        var id = UUID()
        var date: Date
    }

    var id = UUID()
    var title = ""
    var author = ""
    var totalPages: Int?
    var currentPage: Int?
    var color = CoverColor.tomato
    var format = BookFormat.print
    var hours: Int?
    var minutes: Int?
    var placeHours: Int?
    var placeMinutes: Int?
    var speed = 1.0
    var coverData: Data?
    var genre: Genre?
    var status = BookStatus.reading
    var knowsFinish = true
    var finishedAt = Date()
    var pastReads: [PastRead] = []
    private var lastRead: UUID?
    var hasTarget = false
    var target = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    var found: FoundBook?

    init(title: String = "") {
        self.title = title
        color = CoverColor.allCases.randomElement() ?? .tomato
    }

    init(_ found: FoundBook) {
        title = found.title
        author = found.author
        totalPages = found.pages > 0 ? found.pages : nil
        genre = found.genre
        if found.isAudio {
            format = .audio
            hours = found.audioMinutes / 60
            minutes = found.audioMinutes % 60
        }
        self.found = found
        color = CoverColor.allCases.randomElement() ?? .tomato
    }

    init(_ book: Book) {
        title = book.title
        author = book.author
        totalPages = book.totalPages > 0 ? book.totalPages : nil
        currentPage = book.currentPage
        color = book.color
        coverData = book.coverData
        genre = book.genre
        status = book.status
        knowsFinish = status != .finished || book.finishedAt != nil
        finishedAt = book.finishedAt ?? Date()
        pastReads = book.pastFinishes.map { PastRead(date: $0) }
        format = book.format
        speed = book.speed
        if book.audioLength > 0 {
            hours = book.audioLength / 3600
            minutes = book.audioLength / 60 % 60
        }
        placeHours = book.audioPosition / 3600
        placeMinutes = book.audioPosition / 60 % 60
        hasTarget = book.targetDate != nil
        if let date = book.targetDate { target = date }
    }

    // Typed numbers are kept to a sensible size, since huge ones would overflow.
    private static func seconds(_ hours: Int?, _ minutes: Int?) -> Int {
        min(999, max(0, hours ?? 0)) * 3600 + min(999, max(0, minutes ?? 0)) * 60
    }
    var pageCount: Int { min(20_000, max(0, totalPages ?? 0)) }
    var page: Int { min(pageCount, max(0, currentPage ?? 0)) }
    var audioLength: Int { Self.seconds(hours, minutes) }
    var audioPosition: Int { min(audioLength, Self.seconds(placeHours, placeMinutes)) }
    /// The length only has to be known while you are reading.
    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
            && (status != .reading || (format == .audio ? audioLength > 0 : pageCount > 0))
    }

    /// Taking a finished book off the shelf means reading it again, which keeps the earlier finish.
    mutating func move(to new: BookStatus) {
        if status == .finished, new != .finished {
            let read = PastRead(date: finishedAt)
            if knowsFinish { pastReads.append(read) }
            lastRead = knowsFinish ? read.id : nil
            currentPage = 0
            placeHours = 0
            placeMinutes = 0
        } else if new == .finished, let i = pastReads.firstIndex(where: { $0.id == lastRead }) {
            // Back on the shelf without having left it.
            finishedAt = pastReads.remove(at: i).date
        }
        status = new
    }
}

extension BookDraft {
    /// Writes the draft to the book, or to a new one. Nil if it could not be saved.
    @MainActor @discardableResult
    func save(to book: Book?, in context: ModelContext, settings: SettingsStore) -> Book? {
        let target = book ?? Book(title: "", author: "", totalPages: 0, color: color)
        if book == nil { context.insert(target) }
        let wasFinished = book != nil && target.status == .finished
        let wasReading = book != nil && target.status == .reading
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.author = author
        target.totalPages = pageCount
        target.color = color
        target.coverData = coverData
        target.genre = genre
        target.format = format
        target.audioLength = format == .audio ? audioLength : 0
        target.speed = speed
        target.status = status
        target.pastFinishes = pastReads.map(\.date)
        switch status {
        case .finished:
            target.currentPage = target.totalPages
            target.audioPosition = target.audioLength
            target.finishedAt = knowsFinish ? finishedAt : nil
        case .reading:
            target.currentPage = page
            // The fields only hold whole minutes, so leave the exact place alone unless they changed.
            if target.audioPosition / 60 != audioPosition / 60 { target.audioPosition = audioPosition }
            target.finishedAt = nil
            // Nothing is left to log at the end, so it belongs on the shelf.
            if target.progress >= 1 {
                target.status = .finished
                target.finishedAt = Date()
            }
        case .stopped:
            target.currentPage = page
            if target.audioPosition / 60 != audioPosition / 60 { target.audioPosition = audioPosition }
            target.finishedAt = nil
        case .wantToRead:
            target.finishedAt = nil
            if wasFinished {
                target.currentPage = 0
                target.audioPosition = 0
            }
        }
        if wasFinished, status != .finished { target.rereadFrom = Date() }
        target.targetDate = hasTarget && target.status == .reading ? self.target : nil
        guard ReadingActions.save(context) else { return nil }
        // Starting a book makes it the one the quick buttons add to.
        if !wasReading, target.status == .reading { settings.value.currentBookID = target.id }
        return target
    }
}
