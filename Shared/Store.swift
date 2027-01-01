import Foundation
import SwiftData
import WidgetKit

enum AppGroup {
    static let id = "group.com.rainmaker07.readinglog.shared"
    static let defaults = UserDefaults(suiteName: id) ?? .standard
}

/// Sample data for screenshots and tests, never written to disk.
enum Demo {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-demo")
    static let isDark = isOn && ProcessInfo.processInfo.arguments.contains("-dark")
    /// Every picture is ready to choose.
    static let isUnlocked = isOn && ProcessInfo.processInfo.arguments.contains("-unlocked")
    /// Starts with the sample audiobook selected.
    static let isAudio = isOn && ProcessInfo.processInfo.arguments.contains("-audio")
}

enum Store {
    static let container: ModelContainer = {
        let schema = Schema([Book.self, ReadingEntry.self])
        let config: ModelConfiguration
        if Demo.isOn {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id) {
            config = ModelConfiguration(schema: schema, url: folder.appending(path: "ReadingLog.store"), cloudKitDatabase: .none)
        } else {
            config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
        do { return try ModelContainer(for: schema, configurations: config) }
        catch { fatalError("The reading log could not be opened: \(error)") }
    }()

    /// The book quick-add buttons apply to.
    @MainActor
    static func currentBook(in context: ModelContext, settings: ReadingSettings, format: BookFormat? = nil) -> Book? {
        let reading = BookStatus.reading.rawValue
        let all = (try? context.fetch(FetchDescriptor<Book>(
            predicate: #Predicate<Book> { $0.statusRaw == reading },
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))) ?? []
        let books = all.filter { format == nil || $0.format == format }
        return books.first { $0.id == settings.currentBookID } ?? books.first
    }
}

/// Every change to the log goes through here, so pages, book progress and
/// widgets always agree. When a save fails everything goes back to how it was.
@MainActor
enum ReadingActions {
    /// Set by the app: what to do after a save, and when one fails.
    static var didSave: @MainActor () -> Void = {}
    static var didFail: @MainActor () -> Void = {}

    /// Gives back what was logged, or nil if there was nothing to log or it could not be saved.
    @discardableResult
    static func log(in context: ModelContext, settings: SettingsStore, book: Book?, pages: Int, seconds: Int,
                    audioAdvance: Int = 0, movesBook: Bool = true, note: String = "", isQuote: Bool = false, quotePage: Int = 0,
                    date: Date = Date()) -> ReadingEntry? {
        guard let entry = add(in: context, book: book, pages: pages, seconds: seconds, audioAdvance: audioAdvance, movesBook: movesBook,
                              note: note, isQuote: isQuote, quotePage: quotePage, date: date) else { return nil }
        guard save(context) else { return nil }
        keepPicture(for: [entry], settings)
        return entry
    }

    /// Logs a session, with an entry for each day it ran on. Gives back the last one.
    static func log(_ parts: [SessionPart], in context: ModelContext, settings: SettingsStore, book: Book?, pages: Int,
                    audioAdvance: Int, note: String, isQuote: Bool, quotePage: Int) -> ReadingEntry? {
        let shares = parts.map(\.seconds)
        let read = Stats.split(pages, by: shares), heard = Stats.split(audioAdvance, by: shares)
        let entries = parts.indices.compactMap { i in
            let isLast = i == parts.count - 1
            return add(in: context, book: book, pages: read[i], seconds: shares[i], audioAdvance: heard[i], movesBook: true,
                       note: isLast ? note : "", isQuote: isLast && isQuote, quotePage: isLast ? quotePage : 0, date: parts[i].date)
        }
        guard !entries.isEmpty, save(context) else { return nil }
        keepPicture(for: entries, settings)
        return entries.last { $0.finishedBook } ?? entries.last
    }

    private static func add(in context: ModelContext, book: Book?, pages: Int, seconds: Int, audioAdvance: Int, movesBook: Bool,
                            note: String, isQuote: Bool, quotePage: Int, date: Date) -> ReadingEntry? {
        let audio = book?.isAudio == true
        var pages = audio ? 0 : max(0, pages)
        var advance = audio && movesBook ? max(0, audioAdvance) : 0
        if let book, movesBook {
            if book.totalPages > 0 { pages = min(pages, book.pagesLeft) }
            if book.audioLength > 0 { advance = min(advance, book.audioLeft) }
        }
        guard pages > 0 || seconds > 0 || advance > 0 || !note.isEmpty else { return nil }
        let entry = ReadingEntry(date: date, pages: pages, seconds: max(0, seconds), note: note, book: book)
        entry.audioAdvance = advance
        entry.movesBook = movesBook
        entry.isQuote = isQuote
        entry.quotePage = max(0, quotePage)
        context.insert(entry)
        if let book, movesBook { move(book, pages: pages, advance: advance, by: entry) }
        return entry
    }

    /// Moves the bookmark, and finishes the book when that reaches the end.
    private static func move(_ book: Book, pages: Int, advance: Int, by entry: ReadingEntry) {
        book.currentPage = max(0, book.currentPage + pages)
        book.audioPosition = max(0, book.audioPosition + advance)
        let reachedLastPage = pages > 0 && book.totalPages > 0 && book.currentPage >= book.totalPages
        let reachedEnd = advance > 0 && book.audioLength > 0 && book.audioPosition >= book.audioLength
        if reachedLastPage || reachedEnd {
            book.status = .finished
            book.finishedAt = entry.date
            entry.finishedBook = true
        } else if entry.finishedBook, book.status == .finished, book.progress < 1 {
            book.status = .reading
            book.finishedAt = nil
            entry.finishedBook = false
        }
    }

    /// A day keeps the picture it was first filled with, even if more is added later.
    private static func keepPicture(for entries: [ReadingEntry], _ settings: SettingsStore) {
        for entry in entries where entry.isReading && settings.value.dayCompanions[entry.dayKey] == nil {
            settings.value.dayCompanions[entry.dayKey] = settings.value.companion.rawValue
        }
    }

    /// Corrects an entry. The bookmark moves by the difference, if this entry moved it.
    @discardableResult
    static func edit(_ entry: ReadingEntry, pages: Int, seconds: Int, date: Date? = nil, note: String, isQuote: Bool, quotePage: Int,
                     in context: ModelContext, settings: SettingsStore) -> Bool {
        var pages = entry.isAudio ? 0 : max(0, pages)
        let seconds = max(0, seconds)
        if let date {
            entry.date = date
            entry.dayKey = Stats.dayKey(date, .current)
        }
        if let book = entry.book, book.isAt(entry) {
            if book.totalPages > 0 { pages = min(pages, entry.pages + book.pagesLeft) }
            var advance = entry.audioAdvance
            if entry.isAudio, seconds != entry.seconds {
                advance = Int((Double(seconds) * book.speed).rounded())
                if book.audioLength > 0 { advance = min(advance, entry.audioAdvance + book.audioLeft) }
            }
            move(book, pages: pages - entry.pages, advance: advance - entry.audioAdvance, by: entry)
            if entry.finishedBook, date != nil { book.finishedAt = entry.date }
            entry.audioAdvance = advance
        }
        entry.pages = pages
        entry.seconds = seconds
        entry.note = note
        entry.isQuote = isQuote
        entry.quotePage = max(0, quotePage)
        guard save(context) else { return false }
        keepPicture(for: [entry], settings)
        return true
    }

    static func delete(_ entry: ReadingEntry, in context: ModelContext) {
        if let book = entry.book {
            if book.isAt(entry) {
                book.currentPage = max(0, book.currentPage - entry.pages)
                book.audioPosition = max(0, book.audioPosition - entry.audioAdvance)
                if entry.finishedBook, book.status == .finished {
                    book.status = .reading
                    book.finishedAt = nil
                }
            } else if entry.finishedBook {
                book.pastFinishes.removeAll { Calendar.current.isDate($0, inSameDayAs: entry.date) }
            }
        }
        context.delete(entry)
        save(context)
    }

    /// Removes a book but keeps what was logged for it, in the book's colour.
    static func delete(_ book: Book, in context: ModelContext) {
        for entry in book.entries { entry.colorRaw = book.colorRaw }
        context.delete(book)
        save(context)
    }

    /// Waits until the screens showing it have closed, as drawing something deleted would crash.
    static func deleteAfterClosing(_ work: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(0.7))
            work()
        }
    }

    /// Takes back whatever was logged last for today. Notes on their own are left alone.
    static func undoLast(in context: ModelContext, today: Date = Date()) {
        let day = Stats.dayKey(today, .current)
        var latest = FetchDescriptor<ReadingEntry>(
            predicate: #Predicate<ReadingEntry> { $0.dayKey == day && ($0.pages > 0 || $0.seconds > 0 || $0.audioAdvance > 0) },
            sortBy: [SortDescriptor(\.addedAt, order: .reverse), SortDescriptor(\.date, order: .reverse)])
        latest.fetchLimit = 1
        if let entry = try? context.fetch(latest).first { delete(entry, in: context) }
    }

    /// Entries from before days were kept get the day they fall on now.
    static func fillInDays(in context: ModelContext) {
        let old = (try? context.fetch(FetchDescriptor<ReadingEntry>(predicate: #Predicate<ReadingEntry> { $0.dayKey == "" }))) ?? []
        guard !old.isEmpty else { return }
        for entry in old { entry.dayKey = Stats.dayKey(entry.date, .current) }
        save(context)
    }

    @discardableResult
    static func noteForFeats(_ context: ModelContext) {
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        SettingsStore.shared.value.noteForFeats(stopped: books.filter { $0.status == .stopped }.map(\.id))
    }

    static func save(_ context: ModelContext) -> Bool {
        do { try context.save() } catch {
            context.rollback()
            didFail()
            return false
        }
        noteForFeats(context)
        WidgetRefresh.request()
        didSave()
        return true
    }
}

/// Saving the log and the settings together should refresh the widgets once.
@MainActor
enum WidgetRefresh {
    private static var isWaiting = false

    static func request() {
        guard !isWaiting else { return }
        isWaiting = true
        Task {
            isWaiting = false
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
