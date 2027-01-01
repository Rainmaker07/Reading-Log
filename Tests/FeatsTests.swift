import XCTest
@testable import ReadingLog

final class FeatsTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func reading(_ date: Date, book: UUID? = nil, seconds: Int = 60, isAudio: Bool = false) -> Feats.Reading {
        Feats.Reading(date: date, addedAt: date, seconds: seconds, isAudio: isAudio, isQuote: false, isReading: true, bookID: book)
    }

    func testLateNightsAndEarlyMorningsCountFromTheStart() {
        let done = Feats.done([
            reading(at(2027, 3, 1, 23)), reading(at(2027, 3, 2, 1)),
            reading(at(2027, 3, 3, 6)), reading(at(2026, 3, 1, 23)),
        ], [], since: at(2027, 1, 1), stopped: [:], calendar: calendar)
        XCTAssertEqual(done[.bat], 1)
        XCTAssertEqual(done[.rooster], 1)
    }

    func testEarlierReadingCountsForTheLifetimeOnes() {
        let book = UUID()
        let titles = [Feats.Title(id: book, genre: .mystery, finishes: [at(2026, 4, 1)])]
        let done = Feats.done([reading(at(2026, 1, 1), book: book, seconds: 26 * 3600, isAudio: true)], titles,
                              since: at(2027, 1, 1), stopped: [:], calendar: calendar)
        XCTAssertEqual(done[.whale], 26)
        XCTAssertEqual(done[.tortoise], 1)
        XCTAssertEqual(done[.raven], 1)
        XCTAssertEqual(done[.kangaroo], 0)
        XCTAssertEqual(Feats.earned(done), [.whale, .tortoise])
    }

    func testFinishingABookYouHadGivenUpOn() {
        let book = UUID()
        let titles = [Feats.Title(id: book, genre: nil, finishes: [at(2027, 5, 9)])]
        let done = Feats.done([], titles, since: at(2027, 1, 1), stopped: [book.uuidString: at(2027, 5, 1)], calendar: calendar)
        XCTAssertEqual(done[.kangaroo], 1)
    }
}
