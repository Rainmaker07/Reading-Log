import XCTest
import SwiftData
@testable import ReadingLog

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

final class GoalHistoryTests: XCTestCase {
    func testANewGoalLeavesEarlierDaysAlone() {
        var settings = ReadingSettings()
        settings.pagesGoal = 20
        let entries = [EntryInfo(date: at(2026, 6, 1), pages: 20, seconds: 600, color: .teal),
                       EntryInfo(date: at(2026, 6, 9), pages: 20, seconds: 600, color: .teal)]
        settings.changeGoal(from: "2026-06-09") { $0.pagesGoal = 40 }
        var stats = Stats(entries: entries, settings: settings, calendar: utc)
        XCTAssertEqual(stats.fraction(on: at(2026, 6, 1)), 1)
        XCTAssertEqual(stats.fraction(on: at(2026, 6, 9)), 0.5)
        XCTAssertEqual(stats.fullDays(), 1)

        // Counting in minutes from the next day on.
        settings.changeGoal(from: "2026-06-10") { $0.unit = .minutes }
        stats = Stats(entries: entries, settings: settings, calendar: utc)
        XCTAssertEqual(stats.total(on: at(2026, 6, 1)), 20)
        XCTAssertEqual(stats.goal(on: at(2026, 6, 10)).unit, .minutes)
        XCTAssertEqual(settings.goalHistory.count, 3)
    }

    func testTryingOutGoalsInOneDayKeepsTheLast() {
        var settings = ReadingSettings()
        for pages in [35, 40, 45] { settings.changeGoal(from: "2026-06-09") { $0.pagesGoal = pages } }
        XCTAssertEqual(settings.goalHistory.count, 2)
        XCTAssertEqual(settings.goal(on: "2026-06-08").amount, 30)
        XCTAssertEqual(settings.goal(on: "2026-06-09").amount, 45)
    }

    func testOtherSettingsAreNoNewGoal() {
        var settings = ReadingSettings()
        settings.changeGoal(from: "2026-06-09") { $0.yearGoal = 50 }
        XCTAssertTrue(settings.goalHistory.isEmpty)
    }

    func testPaceIsSaidKindly() {
        func message(_ finished: Int) -> String { Stats.paceMessage(finished: finished, goal: 24, today: at(2026, 6, 9), calendar: utc) }
        XCTAssertEqual(message(8), "2 books to catch up")
        XCTAssertEqual(message(9), "1 book to catch up")
        XCTAssertEqual(message(10), "On pace")
        XCTAssertEqual(message(13), "3 ahead")
        XCTAssertEqual(message(24), "Goal met")
    }

    func testLockedPicturesShowHowFarYouAre() {
        for c in Companion.allCases {
            guard let progress = c.progress(fullDays: 1, longestStreak: 1, books: 1) else { continue }
            XCTAssertEqual(progress.done >= progress.goal, c.isUnlocked(fullDays: 1, longestStreak: 1, books: 1), c.title)
        }
        XCTAssertEqual(Companion.hedgehog.progress(fullDays: 1, longestStreak: 9, books: 9)?.text, "1 of 2 days")
    }
}

final class DayTests: XCTestCase {
    /// Read at 23:30 in Tokyo, looked at from London.
    func testAnEntryStaysOnTheDayItWasLogged() {
        let entry = EntryInfo(date: at(2026, 6, 9, 14, 30), pages: 20, seconds: 0, color: .teal, day: "2026-06-10")
        let stats = Stats(entries: [entry], settings: ReadingSettings(), calendar: utc)
        XCTAssertEqual(stats.total(on: at(2026, 6, 10)), 20)
        XCTAssertEqual(stats.total(on: at(2026, 6, 9)), 0)
        XCTAssertEqual(stats.streak(today: at(2026, 6, 10)), 1)
    }

    private func session(from start: Date) -> SessionState {
        SessionState(bookID: UUID(), title: "", author: "", colorRaw: 0, runningSince: start)
    }

    func testReadingPastMidnightCountsForBothDays() {
        let start = Calendar.current.startOfDay(for: at(2026, 6, 10))
        let end = start.addingTimeInterval(1200)
        var s = session(from: start.addingTimeInterval(-2400))
        s.toggle(at: end)
        let parts = s.parts(at: end)
        XCTAssertEqual(parts.map(\.seconds), [2400, 1200])
        XCTAssertEqual(parts.map { Stats.dayKey($0.date, .current) },
                       [Stats.dayKey(start.addingTimeInterval(-1), .current), Stats.dayKey(end, .current)])
        XCTAssertEqual(Stats.split(31, by: parts.map(\.seconds)), [20, 11])
    }

    func testAMomentPastMidnightIsNoDayOfItsOwn() {
        let midnight = Calendar.current.startOfDay(for: at(2026, 6, 10))
        let late = session(from: midnight.addingTimeInterval(-1800)).parts(at: midnight.addingTimeInterval(30))
        XCTAssertEqual(late.map(\.seconds), [1830])
        XCTAssertLessThan(late[0].date, midnight)
        let early = session(from: midnight.addingTimeInterval(-30)).parts(at: midnight.addingTimeInterval(1800))
        XCTAssertEqual(early.map(\.seconds), [1830])
        XCTAssertGreaterThan(early[0].date, midnight)
    }

    func testAPausedSessionKeepsItsDays() {
        let midnight = Calendar.current.startOfDay(for: at(2026, 6, 10))
        var s = session(from: midnight.addingTimeInterval(-3600))
        s.toggle(at: midnight.addingTimeInterval(-1800))
        s.toggle(at: midnight.addingTimeInterval(8 * 3600))
        s.toggle(at: midnight.addingTimeInterval(8 * 3600 + 600))
        XCTAssertEqual(s.parts(at: midnight.addingTimeInterval(9 * 3600)).map(\.seconds), [1800, 600])
        XCTAssertEqual(s.elapsed(at: midnight), 2400)
    }

    func testASessionFromAnOlderVersionStillAddsUp() {
        let now = Calendar.current.startOfDay(for: at(2026, 6, 10)).addingTimeInterval(40_000)
        var s = session(from: now.addingTimeInterval(-600))
        s.accumulated = 300
        XCTAssertEqual(s.parts(at: now), [SessionPart(date: now, seconds: 900)])
    }

    func testSplitAlwaysAddsUp() {
        for total in [0, 1, 7, 100] {
            for weights in [[1], [0, 0], [3, 1], [1, 1, 1], [599, 1]] {
                XCTAssertEqual(Stats.split(total, by: weights).reduce(0, +), total)
            }
        }
    }

    func testAForgottenTimerIsNoticed() {
        let start = at(2026, 6, 9)
        var s = session(from: start)
        XCTAssertFalse(s.isForgotten(at: start.addingTimeInterval(3600)))
        XCTAssertTrue(s.isForgotten(at: start.addingTimeInterval(4 * 3600)))
        s.confirmedAt = start.addingTimeInterval(4 * 3600)
        XCTAssertFalse(s.isForgotten(at: start.addingTimeInterval(5 * 3600)))
        XCTAssertTrue(s.isForgotten(at: start.addingTimeInterval(8 * 3600)))
        s.toggle(at: start.addingTimeInterval(8 * 3600))
        XCTAssertFalse(s.isForgotten(at: start.addingTimeInterval(20 * 3600)))
    }
}

@MainActor
final class RereadTests: XCTestCase {
    private var container: ModelContainer!
    private var before = ReadingSettings()
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(for: Book.self, ReadingEntry.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        before = SettingsStore.shared.value
    }

    override func tearDown() async throws { SettingsStore.shared.value = before }

    private func book(_ page: Int, _ status: BookStatus = .reading) -> Book {
        let b = Book(title: "Emma", author: "", totalPages: 100, currentPage: page, color: .teal, status: status)
        context.insert(b)
        return b
    }

    @discardableResult
    private func log(_ book: Book, _ pages: Int, on date: Date = Date(), moves: Bool = true) -> ReadingEntry? {
        ReadingActions.log(in: context, settings: .shared, book: book, pages: pages, seconds: 0, movesBook: moves, date: date)
    }

    func testReadingAgainKeepsTheEarlierFinish() {
        let b = book(90)
        log(b, 10)
        XCTAssertEqual([b].finished(inYearOf: Date()).count, 1)
        b.readAgain()
        XCTAssertEqual(b.currentPage, 0)
        XCTAssertEqual([b].finished(inYearOf: Date()).count, 1, "Starting again must not take the first read off the shelf")
        log(b, 100)
        XCTAssertEqual([b].finished(inYearOf: Date()).count, 2)
    }

    func testTheFormKeepsTheEarlierFinishToo() {
        let b = book(100, .finished)
        b.finishedAt = at(2024, 3, 1)
        var draft = BookDraft(b)
        draft.move(to: .reading)
        draft.save(to: b, in: context, settings: .shared)
        XCTAssertEqual(b.status, .reading)
        XCTAssertEqual(b.currentPage, 0)
        XCTAssertEqual(b.finishes, [at(2024, 3, 1)])
    }

    func testChangingYourMindInTheFormChangesNothing() {
        let b = book(100, .finished)
        b.finishedAt = at(2024, 3, 1)
        for other in [BookStatus.reading, .wantToRead] {
            var draft = BookDraft(b)
            draft.move(to: other)
            draft.move(to: .finished)
            draft.save(to: b, in: context, settings: .shared)
            XCTAssertEqual(b.finishes, [at(2024, 3, 1)])
            XCTAssertNil(b.rereadFrom)
        }
    }

    func testTheFinishDateCanBeChosenOrLeftOut() throws {
        var draft = BookDraft(title: "Kim")
        draft.totalPages = 300
        draft.move(to: .finished)
        draft.finishedAt = at(2021, 5, 4)
        let kim = try XCTUnwrap(draft.save(to: nil, in: context, settings: .shared))
        XCTAssertEqual([kim].finished(inYearOf: at(2021, 1, 1)).count, 1)
        XCTAssertEqual([kim].finished(inYearOf: Date()).count, 0)
        XCTAssertEqual([kim].finishedHere(), 0, "An older read earns no picture")

        draft = BookDraft(kim)
        draft.knowsFinish = false
        draft.save(to: kim, in: context, settings: .shared)
        XCTAssertEqual(kim.finishes, [])
        XCTAssertFalse(BookDraft(kim).knowsFinish)
    }

    func testDeletingAnEntryOfAnEarlierReadLeavesYourPlace() throws {
        let b = book(90)
        let first = try XCTUnwrap(log(b, 10, on: Date().addingTimeInterval(-86_400 * 30)))
        b.readAgain()
        log(b, 25)
        ReadingActions.delete(first, in: context)
        XCTAssertEqual(b.currentPage, 25)
        XCTAssertEqual(b.status, .reading)
        XCTAssertEqual(b.finishes, [], "The entry that finished it is gone, so that finish is too")
    }

    func testEditingAnEntryMovesTheBookmarkByTheDifference() throws {
        let b = book(10)
        let entry = try XCTUnwrap(log(b, 20))
        func edit(_ pages: Int) {
            ReadingActions.edit(entry, pages: pages, seconds: 600, note: "Good", isQuote: false, quotePage: 0, in: context, settings: .shared)
        }
        edit(5)
        XCTAssertEqual(b.currentPage, 15)
        XCTAssertEqual(entry.seconds, 600)
        edit(500)
        XCTAssertEqual(entry.pages, 90)
        XCTAssertEqual(b.status, .finished)
        XCTAssertTrue(entry.finishedBook)
        edit(30)
        XCTAssertEqual(b.currentPage, 40)
        XCTAssertEqual(b.status, .reading)
        XCTAssertNil(b.finishedAt)
        XCTAssertFalse(entry.finishedBook)
    }

    func testMovingAnEntryToAnotherDay() throws {
        let b = book(0)
        let entry = try XCTUnwrap(log(b, 20))
        ReadingActions.edit(entry, pages: 20, seconds: 0, date: at(2026, 1, 5), note: "", isQuote: false, quotePage: 0, in: context, settings: .shared)
        XCTAssertEqual(entry.dayKey, Stats.dayKey(at(2026, 1, 5), .current))
        XCTAssertEqual(b.currentPage, 20)
    }

    func testAddingToAPastDayCanLeaveTheBookmark() throws {
        let b = book(40)
        let entry = try XCTUnwrap(log(b, 15, on: at(2026, 1, 5), moves: false))
        XCTAssertEqual(b.currentPage, 40)
        ReadingActions.edit(entry, pages: 10, seconds: 0, note: "", isQuote: false, quotePage: 0, in: context, settings: .shared)
        ReadingActions.delete(entry, in: context)
        XCTAssertEqual(b.currentPage, 40)
    }

    func testAQuoteIsNotReading() throws {
        let b = book(40)
        log(b, 5)
        let quote = ReadingActions.log(in: context, settings: .shared, book: b, pages: 0, seconds: 0, note: "A line", isQuote: true, quotePage: 12)
        XCTAssertEqual(quote?.isReading, false)
        let stats = Stats(entries: [try XCTUnwrap(quote).info], settings: ReadingSettings())
        XCTAssertFalse(stats.hasRead(on: Date()))
        XCTAssertEqual(stats.streak(today: Date()), 0)
        ReadingActions.undoLast(in: context)
        let left = try context.fetch(FetchDescriptor<ReadingEntry>())
        XCTAssertEqual(left.map(\.note), ["A line"], "Undo takes back the reading, not the quote")
        XCTAssertEqual(b.currentPage, 40)
    }

    func testASessionPastMidnightIsLoggedOnBothDays() throws {
        let b = book(0)
        let midnight = Calendar.current.startOfDay(for: Date())
        let parts = [SessionPart(date: midnight.addingTimeInterval(-1), seconds: 2400), SessionPart(date: midnight.addingTimeInterval(60), seconds: 1200)]
        let last = ReadingActions.log(parts, in: context, settings: .shared, book: b, pages: 30, audioAdvance: 0, note: "Late", isQuote: false, quotePage: 0)
        let all = try context.fetch(FetchDescriptor<ReadingEntry>()).sorted { $0.date < $1.date }
        XCTAssertEqual(all.map(\.pages), [20, 10])
        XCTAssertEqual(all.map(\.note), ["", "Late"])
        XCTAssertEqual(last?.id, all.last?.id)
        XCTAssertEqual(b.currentPage, 30)
    }

    func testAnImportedBookWithoutALengthCanBeLogged() {
        let b = book(0)
        b.totalPages = 0
        XCTAssertEqual(log(b, 12)?.pages, 12)
        XCTAssertEqual(b.currentPage, 12)
        XCTAssertEqual(b.status, .reading)
        XCTAssertEqual(b.placeText, "Page 12")
    }
}
