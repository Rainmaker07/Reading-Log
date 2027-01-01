import XCTest
import SwiftData
@testable import ReadingLog

final class StatsTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    private func day(_ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: d, hour: hour))!
    }
    private func entry(_ d: Int, _ pages: Int, seconds: Int = 0, book: UUID? = nil, hour: Int = 12) -> EntryInfo {
        EntryInfo(date: day(d, hour: hour), pages: pages, seconds: seconds, bookID: book, color: .teal)
    }
    private func stats(_ entries: [EntryInfo], _ change: (inout ReadingSettings) -> Void = { _ in }) -> Stats {
        var s = ReadingSettings()
        s.pagesGoal = 50
        change(&s)
        return Stats(entries: entries, settings: s, calendar: calendar)
    }

    func testStreakIgnoresUnreadToday() {
        XCTAssertEqual(stats([entry(7, 5), entry(8, 5)]).streak(today: day(9)), 2)
        XCTAssertEqual(stats([entry(7, 5), entry(8, 5), entry(9, 1)]).streak(today: day(9)), 3)
    }

    func testMissedDayBreaksStreakButRestDayDoesNot() {
        let entries = [entry(5, 5), entry(7, 5), entry(8, 5)]
        XCTAssertEqual(stats(entries).streak(today: day(8)), 2)
        XCTAssertEqual(stats(entries) { $0.restDays = ["2026-06-06"] }.streak(today: day(8)), 3)
        // 6 June 2026 is a Saturday.
        XCTAssertEqual(stats(entries) { $0.restWeekdays = [7] }.streak(today: day(8)), 3)
    }

    func testStreakEndsWhenEveryDayIsARestDay() {
        XCTAssertEqual(stats([entry(1, 5)]) { $0.restWeekdays = Set(1...7) }.streak(today: day(9)), 1)
        XCTAssertEqual(stats([]).streak(today: day(9)), 0)
    }

    func testLongestStreak() {
        XCTAssertEqual(stats([entry(1, 1), entry(2, 1), entry(3, 1), entry(6, 1)]).longestStreak(today: day(9)), 3)
    }

    func testLayersStackByBookAndStopAtFull() {
        let a = UUID(), b = UUID()
        let s = stats([entry(9, 10, book: a, hour: 8), entry(9, 20, book: b, hour: 9), entry(9, 5, book: a, hour: 10)])
        let layers = s.layers(on: day(9))
        XCTAssertEqual(layers.map(\.id), [a.uuidString, b.uuidString])
        XCTAssertEqual(layers[0].top, 0.3, accuracy: 0.001)
        XCTAssertEqual(layers[1].top, 0.7, accuracy: 0.001)
        XCTAssertEqual(stats([entry(9, 500)]).layers(on: day(9)).last?.top, 1)
    }

    func testMinutesGoal() {
        let s = stats([entry(9, 3, seconds: 900)]) { $0.unit = .minutes; $0.minutesGoal = 30 }
        XCTAssertEqual(s.total(on: day(9)), 15)
        XCTAssertEqual(s.fraction(on: day(9)), 0.5)
    }

    func testListeningFillsEitherGoal() {
        var listened = entry(9, 0, seconds: 1200)
        listened.isAudio = true
        let both = [entry(9, 10), listened]
        XCTAssertEqual(stats(both).total(on: day(9)), 20)
        XCTAssertEqual(stats(both) { $0.countListening = false }.total(on: day(9)), 10)
        XCTAssertEqual(stats(both) { $0.unit = .minutes }.total(on: day(9)), 20)
        XCTAssertEqual(stats([listened]).streak(today: day(9)), 1)
    }

    func testPagesPerDayAndPace() {
        XCTAssertEqual(Stats.pagesPerDay(left: 512, until: day(30), today: day(9), calendar: calendar), 24)
        XCTAssertEqual(Stats.pagesPerDay(left: 40, until: day(1), today: day(9), calendar: calendar), 40)
        XCTAssertEqual(Stats.pace(finished: 13, goal: 24, today: day(9), calendar: calendar), 3)
    }

    func testWidgetDayEndsAtTheNextMidnight() {
        for hour in [0, 12, 21, 22, 23] {
            XCTAssertEqual(Stats.nextDay(after: day(9, hour: hour), calendar), day(10, hour: 0), "at \(hour):00")
        }
    }

    func testStreakAcrossAClockChange() {
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        // Clocks go forward on 8 March 2026.
        let entries = (6...10).map { d in
            EntryInfo(date: calendar.date(from: DateComponents(year: 2026, month: 3, day: d, hour: 21))!, pages: 5, seconds: 0, color: .teal)
        }
        let s = stats(entries)
        XCTAssertEqual(s.streak(today: entries[4].date), 5)
        XCTAssertEqual(s.longestStreak(today: entries[4].date), 5)
    }

    func testRunningSessionAddsToTheDay() {
        let book = UUID()
        let s = stats([entry(9, 10)])
        let layers = s.layers(on: day(9), running: entry(9, 5, book: book))
        XCTAssertEqual(layers.last?.id, book.uuidString)
        XCTAssertEqual(layers.last?.top ?? 0, 0.3, accuracy: 0.001)
        XCTAssertEqual(s.total(on: day(9)), 10)
    }

    func testMonthTotals() {
        let may = EntryInfo(date: calendar.date(from: DateComponents(year: 2026, month: 5, day: 31, hour: 23))!, pages: 7, seconds: 0, color: .teal)
        let lastYear = EntryInfo(date: calendar.date(from: DateComponents(year: 2025, month: 6, day: 9))!, pages: 90, seconds: 0, color: .teal)
        let totals = stats([may, lastYear, entry(1, 10), entry(30, 5)]).monthTotals(inYearOf: day(9))
        XCTAssertEqual(totals.count, 12)
        XCTAssertEqual(totals[4], 7)
        XCTAssertEqual(totals[5], 15)
        XCTAssertEqual(totals.reduce(0, +), 22)
    }

    /// Three years of four entries a day should still feel instant.
    func testALongLogStaysFast() {
        let entries = (0..<4380).map { i in
            EntryInfo(date: day(9).addingTimeInterval(Double(-i) * 21_600), pages: 8, seconds: 600, color: .teal)
        }
        let start = Date()
        let s = stats(entries)
        _ = (s.streak(today: day(9)), s.longestStreak(today: day(9)), s.fullDays(), s.monthTotals(inYearOf: day(9)))
        for back in 0..<31 { _ = s.layers(on: day(9).addingTimeInterval(Double(-back) * 86_400)) }
        let time = Date().timeIntervalSince(start)
        print("PERF statistics for \(entries.count) entries: \(Int(time * 1000)) ms")
        XCTAssertLessThan(time, 1)
    }

    func testReadingSpeed() {
        XCTAssertEqual(try XCTUnwrap(stats([entry(9, 20, seconds: 1800), entry(9, 99)]).pagesPerHour()), 40, accuracy: 0.01)
        XCTAssertNil(stats([entry(9, 99)]).pagesPerHour())
    }
}

final class SessionTests: XCTestCase {
    func testPauseAndResumeKeepTime() {
        let t = Date(timeIntervalSince1970: 1000)
        var s = SessionState(bookID: UUID(), title: "", author: "", colorRaw: 0, runningSince: t)
        s.toggle(at: t.addingTimeInterval(60))
        XCTAssertEqual(s.elapsed(at: t.addingTimeInterval(500)), 60)
        s.toggle(at: t.addingTimeInterval(500))
        XCTAssertEqual(s.elapsed(at: t.addingTimeInterval(530)), 90)
        XCTAssertEqual(s.clockStart, t.addingTimeInterval(440))
        XCTAssertEqual(TimeInterval(3725).clock, "1:02:05")
    }
}

final class SettingsTests: XCTestCase {
    func testOlderSavedSettingsStillLoad() throws {
        let s = try JSONDecoder().decode(ReadingSettings.self, from: Data(#"{"unit":"minutes","companion":"gone"}"#.utf8))
        XCTAssertEqual(s.unit, .minutes)
        XCTAssertEqual(s.companion, .cat)
        XCTAssertEqual(s.yearGoal, 12)
    }

    func testRoundTrip() throws {
        var s = ReadingSettings()
        s.companion = .sea
        s.restWeekdays = [1, 7]
        XCTAssertEqual(try JSONDecoder().decode(ReadingSettings.self, from: JSONEncoder().encode(s)), s)
    }
}

final class ArtTests: XCTestCase {
    func testEveryNewPictureHasArtwork() {
        XCTAssertEqual(Companion.allCases.count, 57)
        for c in Companion.allCases where c.kind == .object { XCTAssertNotNil(Artwork.of(c), c.title) }
        for c in Companion.allCases {
            guard let art = Artwork.of(c) else { continue }
            XCTAssertFalse(art.under.isEmpty, c.title)
            for mark in art.under + art.over { XCTAssertFalse(mark.path.isEmpty, c.title) }
            XCTAssertEqual(art.over.isEmpty, c.kind == .object, c.title)
        }
    }

    func testOutlineCost() {
        func time(_ work: () -> Void) -> Int { let start = Date(); work(); return Int(Date().timeIntervalSince(start) * 1000) }
        let all = time { for c in Companion.allCases { _ = c.makeSilhouette() } }
        let one = time { _ = Companion.cat.makeSilhouette() }
        print("PERF outlines: all \(all) ms, one \(one) ms")
    }

    func testEllipseCommand() {
        let bounds = SVGPath.parse("M0 0H1ZE50 40 20 10 90").boundingRect
        XCTAssertEqual(bounds.maxX, 60, accuracy: 0.1)
        XCTAssertEqual(bounds.maxY, 60, accuracy: 0.1)
    }

    func testEveryFigureHasASilhouetteInsideItsBox() {
        for c in Companion.allCases where c.kind == .creature || c.kind == .object {
            let bounds = c.silhouette.boundingRect
            XCTAssertGreaterThan(bounds.height, 250, c.title)
            XCTAssertTrue(c.artBox.insetBy(dx: -2, dy: -2).contains(bounds), "\(c.title): \(bounds) outside \(c.artBox)")
        }
    }

    func testPathParser() {
        XCTAssertEqual(SVGPath.parse("M-10 20H30V-5.5L0 0Z").boundingRect, CGRect(x: -10, y: -5.5, width: 40, height: 25.5))
    }
}

final class CatalogueTests: XCTestCase {
    func testDecodesGoogleBooks() throws {
        let json = #"{"items":[{"id":"a","volumeInfo":{"title":"Emma","authors":["Jane Austen"],"publishedDate":"2009-05-01","pageCount":474,"imageLinks":{"thumbnail":"http://books.google.com/x?id=a&zoom=1&edge=curl"}}},{"id":"b","volumeInfo":{}}]}"#
        let books = try GoogleBooks.decode(Data(json.utf8))
        XCTAssertEqual(books[0].year, 2009)
        XCTAssertEqual(books[0].pages, 474)
        XCTAssertEqual(books[0].coverURL?.absoluteString, "https://books.google.com/x?id=a&zoom=1")
        XCTAssertEqual(books[1].title, "Untitled")
        XCTAssertFalse(books[1].hasCover)
        XCTAssertEqual(try GoogleBooks.decode(Data(#"{"totalItems":0}"#.utf8)), [])
    }

    func testAsksGoogleWithTheKeyAndTheAppsName() {
        let request = GoogleBooks.request("isbn:9781427218377", key: "k", bundleID: "app.id")
        XCTAssertTrue(request.url?.query?.contains("key=k") == true)
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Ios-Bundle-Identifier"), "app.id")
        XCTAssertFalse(GoogleBooks.request("emma", key: "", bundleID: nil).url?.query?.contains("key=") == true)
    }

    func testGoogleComesFirstAndOpenLibraryFillsTheGaps() async throws {
        let google = FoundBook(id: "g", title: "Emma", author: "Jane Austen", pages: 0, year: 2003, source: "Google Books")
        let same = FoundBook(id: "o", title: "Emma: A Novel", author: "Austen", pages: 474, year: 1815, coverID: 7)
        let other = FoundBook(id: "p", title: "Persuasion", author: "Jane Austen", pages: 249)
        let found = try await Catalogue.search("x", first: { _ in [google] }, second: { _ in [other, same] })
        XCTAssertEqual(found.map(\.id), ["g", "p"])
        XCTAssertEqual(found[0].pages, 474)
        XCTAssertEqual(found[0].coverID, 7)
        XCTAssertEqual(found[0].year, 1815)
    }

    func testEitherCatalogueCanAnswerAlone() async throws {
        let book = FoundBook(id: "g", title: "G", author: "", pages: 0)
        let offline: @Sendable (String) async throws -> [FoundBook] = { _ in throw URLError(.notConnectedToInternet) }
        var found = try await Catalogue.search("x", first: offline, second: { _ in [book] })
        XCTAssertEqual(found, [book])
        found = try await Catalogue.search("x", first: { _ in [book] }, second: offline)
        XCTAssertEqual(found, [book])
        found = try await Catalogue.search("x", first: { _ in throw URLError(.badServerResponse) }, second: { _ in [] })
        XCTAssertEqual(found, [], "Google over its limit is not an error")
        do {
            _ = try await Catalogue.search("x", first: offline, second: offline)
            XCTFail("Being offline is not the same as finding nothing")
        } catch {}
    }

    func testRecognisesISBNs() {
        XCTAssertEqual(OpenLibrary.isbn("978-0-14-143958-7"), "9780141439587")
        XCTAssertEqual(OpenLibrary.isbn("0-8044-2957-x"), "080442957X")
        XCTAssertNil(OpenLibrary.isbn("5012345678900"))
        XCTAssertNil(OpenLibrary.isbn("Emma"))
        XCTAssertNil(OpenLibrary.isbn("1984"))
    }

    func testDecodesOpenLibrary() throws {
        let json = #"{"docs":[{"key":"/works/1","title":"Emma","author_name":["Jane Austen"],"number_of_pages_median":474,"cover_i":7},{"key":"/works/2"}]}"#
        let books = try OpenLibrary.decode(Data(json.utf8))
        XCTAssertEqual(books[0].pages, 474)
        XCTAssertEqual(books[0].coverURL?.absoluteString, "https://covers.openlibrary.org/b/id/7-M.jpg")
        XCTAssertEqual(books[1].title, "Untitled")
    }
}

@MainActor
final class SearchTests: XCTestCase {
    private var asked: [String] = []
    private var isOffline = false

    private func makeSearch() -> BookSearch {
        BookSearch(pause: .zero, find: { [self] query in
            asked.append(query)
            if isOffline { throw URLError(.notConnectedToInternet) }
            return [FoundBook(id: query, title: query, author: "", pages: 100)]
        })
    }

    func testComingBackKeepsTheResults() async {
        let search = makeSearch()
        await search.run("emma")
        await search.run("emma")
        XCTAssertEqual(asked, ["emma"])
        XCTAssertEqual(search.results.map(\.title), ["emma"])
        await search.run("walden")
        XCTAssertEqual(search.results.map(\.title), ["walden"])
    }

    func testClearingAndTypingAgainSearchesAgain() async {
        let search = makeSearch()
        await search.run("emma")
        await search.run("")
        XCTAssertTrue(search.results.isEmpty)
        await search.run("emma")
        XCTAssertEqual(asked.count, 2)
        XCTAssertEqual(search.results.count, 1)
    }

    func testAFailedSearchIsTriedAgain() async {
        let search = makeSearch()
        isOffline = true
        await search.run("emma")
        XCTAssertEqual(search.phase, .failed)
        isOffline = false
        await search.run("emma")
        XCTAssertEqual(search.phase, .done)
        XCTAssertEqual(search.results.count, 1)
    }
}

final class StackTests: XCTestCase {
    func testMessages() {
        XCTAssertTrue(StackMilestone.message(height: 0).hasPrefix("Finish a book"))
        XCTAssertTrue(StackMilestone.message(height: 18).hasSuffix("28 cm more and your stack is as tall as a sitting cat."))
        XCTAssertTrue(StackMilestone.message(height: 899.5).hasSuffix("1 cm more and your stack is as tall as a house."))
        for height in [900.0, 2000] {
            XCTAssertTrue(StackMilestone.message(height: height).hasSuffix("taller than a house!"))
        }
    }
}

@MainActor
final class ActionTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(for: Book.self, ReadingEntry.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private func book(_ page: Int) -> Book {
        let b = Book(title: "Emma", author: "", totalPages: 100, currentPage: page, color: .teal)
        context.insert(b)
        return b
    }

    func testLoggingMovesTheBookAndUndoRestoresIt() throws {
        let b = book(10)
        ReadingActions.log(in: context, settings: .shared, book: b, pages: 5, seconds: 0)
        XCTAssertEqual(b.currentPage, 15)
        ReadingActions.undoLast(in: context)
        XCTAssertEqual(b.currentPage, 10)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ReadingEntry>()), 0)
    }

    func testFinishingCapsPagesAndCanBeUndone() {
        let b = book(95)
        let entry = ReadingActions.log(in: context, settings: .shared, book: b, pages: 10, seconds: 0)
        XCTAssertEqual(entry?.pages, 5)
        XCTAssertEqual(b.status, .finished)
        ReadingActions.undoLast(in: context)
        XCTAssertEqual(b.status, .reading)
        XCTAssertNil(b.finishedAt)
        XCTAssertEqual(b.currentPage, 95)
    }

    func testFinishedThisYearInOrder() {
        let now = Date()
        let books = [0.0, -60, -400 * 86_400].map { offset in
            let b = book(100)
            b.status = .finished
            b.finishedAt = now.addingTimeInterval(offset)
            return b
        }
        // A minute ago may be last year just after New Year.
        let found = books.finished(inYearOf: now)
        XCTAssertEqual(found.last?.id, books[0].id)
        XCTAssertFalse(found.contains { $0.id == books[2].id })
    }

    func testRaisingAGoalKeepsEarnedPictures() {
        var settings = ReadingSettings()
        settings.pagesGoal = 5
        let days = (0..<2).map { EntryInfo(date: Date().addingTimeInterval(Double(-$0) * 86_400), pages: 5, seconds: 0, color: .teal) }
        settings.keepEarned(Stats(entries: days, settings: settings), books: [])
        settings.pagesGoal = 100
        XCTAssertTrue(settings.earned(Stats(entries: days, settings: settings), books: []).contains(.hedgehog))
    }

    func testASavedSessionDoesNotComeBackAfterClosingTheApp() throws {
        let name = "session-test"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        let b = book(10)
        let session = SessionManager(defaults: defaults)
        session.start(b)
        // A new manager reads what a freshly opened app would.
        XCTAssertEqual(SessionManager(defaults: defaults).state?.bookID, b.id)
        let entry = session.finish { ReadingActions.log(in: context, settings: .shared, book: b, pages: 5, seconds: 60) }
        XCTAssertEqual(entry?.pages, 5)
        XCTAssertNil(session.state)
        XCTAssertNil(SessionManager(defaults: defaults).state)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ReadingEntry>()), 1)
    }

    func testStartingABookFromUpNextMakesItCurrent() {
        let settings = SettingsStore.shared
        let before = settings.value
        defer { settings.value = before }
        let old = book(10), next = book(0)
        next.status = .wantToRead
        settings.value.currentBookID = old.id

        var draft = BookDraft(next)
        draft.title = "Persuasion"
        draft.save(to: next, in: context, settings: settings)
        XCTAssertEqual(settings.value.currentBookID, old.id, "Still up next")

        draft.status = .reading
        draft.save(to: next, in: context, settings: settings)
        XCTAssertEqual(settings.value.currentBookID, next.id)
        XCTAssertEqual(Store.currentBook(in: context, settings: settings.value)?.title, "Persuasion")

        // Correcting a detail of another book you are reading must not switch to it.
        BookDraft(old).save(to: old, in: context, settings: settings)
        XCTAssertEqual(settings.value.currentBookID, next.id)
    }

    func testFinishDateIsSaved() {
        let settings = SettingsStore.shared
        let before = settings.value
        defer { settings.value = before }
        let b = book(10)
        var draft = BookDraft(b)
        draft.hasTarget = true
        draft.save(to: b, in: context, settings: settings)
        XCTAssertEqual(b.targetDate, draft.target)
    }

    func testNothingToLog() {
        XCTAssertNil(ReadingActions.log(in: context, settings: .shared, book: book(0), pages: 0, seconds: 0))
    }

    private func audiobook(_ position: Int) -> Book {
        let b = book(0)
        b.format = .audio
        b.totalPages = 0
        b.audioLength = 3600
        b.audioPosition = position
        b.speed = 1.5
        return b
    }

    func testListeningMovesTheAudiobookAndUndoRestoresIt() {
        let b = audiobook(600)
        let entry = ReadingActions.log(in: context, settings: .shared, book: b, pages: 0, seconds: 600, audioAdvance: 900)
        XCTAssertEqual(entry?.isAudio, true)
        XCTAssertEqual(b.audioPosition, 1500)
        XCTAssertEqual(b.currentPage, 0)
        ReadingActions.undoLast(in: context)
        XCTAssertEqual(b.audioPosition, 600)
    }

    func testListeningToTheEndFinishesTheBook() {
        let b = audiobook(3000)
        let entry = ReadingActions.log(in: context, settings: .shared, book: b, pages: 0, seconds: 600, audioAdvance: 900)
        XCTAssertEqual(entry?.audioAdvance, 600)
        XCTAssertEqual(b.status, .finished)
        ReadingActions.undoLast(in: context)
        XCTAssertEqual(b.status, .reading)
        XCTAssertEqual(b.audioPosition, 3000)
    }

    func testDeletingABookKeepsItsEntriesAndColour() throws {
        let b = book(0)
        ReadingActions.log(in: context, settings: .shared, book: b, pages: 5, seconds: 0)
        b.color = .plum
        ReadingActions.delete(b, in: context)
        let entry = try XCTUnwrap(context.fetch(FetchDescriptor<ReadingEntry>()).first)
        XCTAssertEqual(entry.pages, 5)
        XCTAssertEqual(entry.info.color, .plum)
    }

    func testUndoRemovesWhatWasLoggedLastEvenIfBackdated() throws {
        let b = book(0)
        let start = Calendar.current.startOfDay(for: Date())
        ReadingActions.log(in: context, settings: .shared, book: b, pages: 5, seconds: 0, date: start.addingTimeInterval(2))
        ReadingActions.log(in: context, settings: .shared, book: b, pages: 7, seconds: 0, date: start.addingTimeInterval(1))
        ReadingActions.undoLast(in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<ReadingEntry>()).map(\.pages), [5])
    }

    func testBackdatingKeepsThatDaysPicture() {
        let settings = SettingsStore.shared
        let before = settings.value
        defer { settings.value = before }
        let past = Date(timeIntervalSince1970: 1_000_000_000)
        let key = Stats.dayKey(past, .current)
        settings.value.dayCompanions[key] = Companion.owl.rawValue
        settings.value.companion = .cat
        ReadingActions.log(in: context, settings: settings, book: book(0), pages: 5, seconds: 0, date: past)
        XCTAssertEqual(settings.value.dayCompanions[key], Companion.owl.rawValue)
    }

    func testHugeTypedNumbersAreKeptSensible() {
        var draft = BookDraft(title: "Emma")
        draft.format = .audio
        draft.hours = .max
        draft.minutes = .max
        XCTAssertLessThan(draft.audioLength, 5_000_000)
        draft.totalPages = .max
        XCTAssertEqual(draft.pageCount, 20_000)
    }
}

/// The log as builds 6 to 10 stored it, before rereads, ratings and days of their own.
enum SecondVersion: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Book.self, ReadingEntry.self] }

    @Model final class Book {
        var id: UUID = UUID()
        var title: String = ""
        var author: String = ""
        var totalPages: Int = 0
        var currentPage: Int = 0
        var colorRaw: Int = 0
        @Attribute(.externalStorage) var coverData: Data?
        var isbn: String?
        var statusRaw: String = "reading"
        var addedAt: Date = Date()
        var finishedAt: Date?
        var targetDate: Date?
        var formatRaw: String = "print"
        var audioLength: Int = 0
        var audioPosition: Int = 0
        var speed: Double = 1
        @Relationship(deleteRule: .nullify, inverse: \SecondVersion.ReadingEntry.book) var entries: [SecondVersion.ReadingEntry] = []
        init(title: String, finishedAt: Date) { self.title = title; totalPages = 100; currentPage = 100; statusRaw = "finished"; self.finishedAt = finishedAt }
    }

    @Model final class ReadingEntry {
        var id: UUID = UUID()
        var date: Date = Date()
        var addedAt: Date = Date()
        var pages: Int = 0
        var seconds: Int = 0
        var note: String = ""
        var colorRaw: Int = 0
        var finishedBook: Bool = false
        var isAudio: Bool = false
        var audioAdvance: Int = 0
        var book: SecondVersion.Book?
        init(pages: Int, date: Date, book: SecondVersion.Book) { self.pages = pages; self.date = date; self.book = book }
    }
}

/// The log as builds 1 to 5 stored it, before audiobooks.
enum FirstVersion: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Book.self, ReadingEntry.self] }

    @Model final class Book {
        var id: UUID = UUID()
        var title: String = ""
        var author: String = ""
        var totalPages: Int = 0
        var currentPage: Int = 0
        var colorRaw: Int = 0
        @Attribute(.externalStorage) var coverData: Data?
        var isbn: String?
        var statusRaw: String = "reading"
        var addedAt: Date = Date()
        var finishedAt: Date?
        var targetDate: Date?
        @Relationship(deleteRule: .nullify, inverse: \FirstVersion.ReadingEntry.book) var entries: [FirstVersion.ReadingEntry] = []
        init(title: String, page: Int) { self.title = title; totalPages = 100; currentPage = page }
    }

    @Model final class ReadingEntry {
        var id: UUID = UUID()
        var date: Date = Date()
        var pages: Int = 0
        var seconds: Int = 0
        var note: String = ""
        var colorRaw: Int = 0
        var finishedBook: Bool = false
        var book: FirstVersion.Book?
        init(pages: Int, book: FirstVersion.Book) { self.pages = pages; self.book = book }
    }
}

@MainActor
final class UpgradeTests: XCTestCase {
    func testTheLogOfBuild10GetsItsDays() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "ReadingLog.store")
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        try autoreleasepool {
            let schema = Schema(versionedSchema: SecondVersion.self)
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = ModelContext(old)
            let book = SecondVersion.Book(title: "Emma", finishedAt: date)
            context.insert(book)
            context.insert(SecondVersion.ReadingEntry(pages: 12, date: date, book: book))
            try context.save()
        }
        let schema = Schema([Book.self, ReadingEntry.self])
        let new = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = ModelContext(new)
        ReadingActions.fillInDays(in: context)
        let book = try XCTUnwrap(context.fetch(FetchDescriptor<Book>()).first)
        XCTAssertEqual(book.finishes, [date])
        XCTAssertEqual(book.rating, 0)
        XCTAssertFalse(book.needsDetails)
        let entry = try XCTUnwrap(book.entries.first)
        XCTAssertEqual(entry.dayKey, Stats.dayKey(date, .current))
        XCTAssertTrue(entry.movesBook)
    }

    func testAnOlderLogOpensWithEverythingInIt() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "ReadingLog.store")
        try autoreleasepool {
            let schema = Schema(versionedSchema: FirstVersion.self)
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = ModelContext(old)
            let book = FirstVersion.Book(title: "Emma", page: 40)
            context.insert(book)
            context.insert(FirstVersion.ReadingEntry(pages: 12, book: book))
            try context.save()
        }
        let schema = Schema([Book.self, ReadingEntry.self])
        let new = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        let context = ModelContext(new)
        let book = try XCTUnwrap(context.fetch(FetchDescriptor<Book>()).first)
        XCTAssertEqual(book.title, "Emma")
        XCTAssertEqual(book.currentPage, 40)
        XCTAssertEqual(book.format, .print)
        XCTAssertEqual(book.speed, 1)
        XCTAssertEqual(book.entries.map(\.pages), [12])
        XCTAssertEqual(book.entries.first?.isAudio, false)
    }
}
