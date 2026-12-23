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
    func testEveryCreatureHasASilhouetteInsideItsBox() {
        for c in Companion.allCases where c.kind == .creature {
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
    func testDecodesOpenLibrary() throws {
        let json = #"{"docs":[{"key":"/works/1","title":"Emma","author_name":["Jane Austen"],"number_of_pages_median":474,"cover_i":7},{"key":"/works/2"}]}"#
        let books = try OpenLibrary.decode(Data(json.utf8))
        XCTAssertEqual(books[0].pages, 474)
        XCTAssertEqual(books[0].coverURL?.absoluteString, "https://covers.openlibrary.org/b/id/7-M.jpg")
        XCTAssertEqual(books[1].title, "Untitled")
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

    func testDeletingABookKeepsItsEntries() throws {
        let b = book(0)
        ReadingActions.log(in: context, settings: .shared, book: b, pages: 5, seconds: 0)
        context.delete(b)
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<ReadingEntry>()).first?.pages, 5)
    }
}
