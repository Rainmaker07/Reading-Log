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
    static func currentBook(in context: ModelContext, settings: ReadingSettings) -> Book? {
        let reading = BookStatus.reading.rawValue
        let books = (try? context.fetch(FetchDescriptor<Book>(
            predicate: #Predicate<Book> { $0.statusRaw == reading },
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))) ?? []
        return books.first { $0.id == settings.currentBookID } ?? books.first
    }
}

/// Every change to the log goes through here, so pages, book progress and
/// widgets always agree.
@MainActor
enum ReadingActions {
    @discardableResult
    static func log(in context: ModelContext, settings: SettingsStore, book: Book?, pages: Int, seconds: Int,
                    audioAdvance: Int = 0, note: String = "", date: Date = Date()) -> ReadingEntry? {
        let audio = book?.isAudio == true
        var pages = audio ? 0 : max(0, pages)
        if let book, book.totalPages > 0 { pages = min(pages, book.pagesLeft) }
        var advance = audio ? max(0, audioAdvance) : 0
        if let book, book.audioLength > 0 { advance = min(advance, book.audioLeft) }
        guard pages > 0 || seconds > 0 || advance > 0 || !note.isEmpty else { return nil }
        let entry = ReadingEntry(date: date, pages: pages, seconds: max(0, seconds), note: note, book: book)
        entry.audioAdvance = advance
        context.insert(entry)
        if let book {
            book.currentPage += pages
            book.audioPosition += advance
            let reachedLastPage = pages > 0 && book.totalPages > 0 && book.currentPage >= book.totalPages
            let reachedEnd = advance > 0 && book.audioLength > 0 && book.audioPosition >= book.audioLength
            if reachedLastPage || reachedEnd {
                book.status = .finished
                book.finishedAt = date
                entry.finishedBook = true
            }
        }
        // A day keeps the picture it was first filled with, even if more is added later.
        let day = Stats.dayKey(date, .current)
        if settings.value.dayCompanions[day] == nil { settings.value.dayCompanions[day] = settings.value.companion.rawValue }
        save(context)
        return entry
    }

    static func delete(_ entry: ReadingEntry, in context: ModelContext) {
        if let book = entry.book {
            book.currentPage = max(0, book.currentPage - entry.pages)
            book.audioPosition = max(0, book.audioPosition - entry.audioAdvance)
            if entry.finishedBook {
                book.status = .reading
                book.finishedAt = nil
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

    static func undoLast(in context: ModelContext, today: Date = Date()) {
        let start = Calendar.current.startOfDay(for: today)
        var latest = FetchDescriptor<ReadingEntry>(predicate: #Predicate<ReadingEntry> { $0.date >= start },
                                                   sortBy: [SortDescriptor(\.addedAt, order: .reverse), SortDescriptor(\.date, order: .reverse)])
        latest.fetchLimit = 1
        if let entry = try? context.fetch(latest).first { delete(entry, in: context) }
    }

    static func save(_ context: ModelContext) {
        do { try context.save() } catch { assertionFailure("Save failed: \(error)") }
        WidgetRefresh.request()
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
