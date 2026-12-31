import XCTest
import SwiftData
@testable import ReadingLog

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()
private func day(_ d: Int) -> Date { utc.date(from: DateComponents(year: 2026, month: 6, day: d, hour: 12))! }
private func stats(_ pages: [Int: Int], rest: Set<String> = []) -> Stats {
    var s = ReadingSettings()
    s.pagesGoal = 10
    s.restDays = rest
    let entries = pages.map { EntryInfo(date: day($0.key), pages: $0.value, seconds: $0.value * 60, color: .teal) }
    return Stats(entries: entries.map { var e = $0; e.bookID = nil; return e }, settings: s, calendar: utc)
}

final class SaverTests: XCTestCase {
    func testBeatingTheGoalThreeTimesEarnsASaverThatCoversAMissedDay() {
        let run = stats([1: 11, 2: 11, 3: 11, 5: 5]).streakRun(today: day(5))
        XCTAssertEqual(run.current, 4)
        XCTAssertEqual(run.saved, [utc.startOfDay(for: day(4))])
        XCTAssertEqual(run.savers, 0)
    }

    func testMeetingTheGoalExactlyEarnsNothing() {
        let run = stats([1: 10, 2: 10, 3: 10, 5: 5]).streakRun(today: day(5))
        XCTAssertEqual(run.current, 1)
        XCTAssertEqual(run.longest, 3)
        XCTAssertEqual(run.savers, 0)
    }

    func testASaverIsKeptWhenItCannotCoverTheGap() {
        let run = stats([1: 11, 2: 11, 3: 11, 7: 5]).streakRun(today: day(7))
        XCTAssertEqual(run.current, 1)
        XCTAssertEqual(run.savers, 1)
        XCTAssertTrue(run.saved.isEmpty)
    }

    func testYesterdayIsCoveredBeforeYouReadToday() {
        XCTAssertEqual(stats([1: 11, 2: 11, 3: 11]).streak(today: day(5)), 3)
    }

    func testNoMoreThanTwoAreHeldAndRestDaysNeedNone() {
        let many = Dictionary(uniqueKeysWithValues: (1...12).map { ($0, 11) })
        XCTAssertEqual(stats(many).streakRun(today: day(12)).savers, 2)
        XCTAssertEqual(stats([1: 11, 2: 11, 3: 11, 6: 1], rest: ["2026-06-04"]).streak(today: day(6)), 4)
    }
}

final class ChallengeTests: XCTestCase {
    private func challenge(_ kind: Challenge.Kind, _ amount: Int, genre: Genre? = nil, _ from: Int = 1, _ to: Int = 20) -> Challenge {
        Challenge(name: "c", kind: kind, amount: amount, genre: genre,
                  from: String(format: "2026-06-%02d", from), to: String(format: "2026-06-%02d", to))
    }

    func testPagesAndMinutesOnlyCountInsideTheDates() {
        let s = stats([1: 50, 2: 30, 3: 30])
        let pages = challenge(.pages, 60, 2, 3).progress(s, books: [])
        XCTAssertEqual(pages.done, 60)
        XCTAssertEqual(pages.completed, utc.startOfDay(for: day(3)))
        XCTAssertNil(challenge(.minutes, 100, 2, 3).progress(s, books: []).completed)
    }

    func testARunNeedsDaysInARow() {
        let s = stats([1: 10, 2: 10, 4: 10, 5: 10, 6: 10])
        XCTAssertEqual(challenge(.run, 4).progress(s, books: []).done, 0)
        let three = challenge(.run, 3).progress(s, books: [])
        XCTAssertEqual(three.completed, utc.startOfDay(for: day(6)))
    }

    func testGenreAndLongBooks() {
        let books = [BookInfo(pages: 200, genre: .mystery, finishes: [day(3)]),
                     BookInfo(pages: 200, genre: .poetry, finishes: [day(4)]),
                     BookInfo(pages: 800, page: 300, isReading: true, genre: .mystery)]
        XCTAssertEqual(challenge(.genre, 2, genre: .mystery).progress(stats([:]), books: books).done, 1)
        XCTAssertEqual(challenge(.books, 2).progress(stats([:]), books: books).completed, day(4))
        let long = challenge(.chunk, 1).progress(stats([:]), books: books)
        XCTAssertEqual(long.done, 300)
        XCTAssertEqual(long.total, 800)
    }

    func testAnOldChallengeCloses() {
        let c = challenge(.pages, 100, 1, 3)
        let progress = c.progress(stats([1: 5]), books: [])
        XCTAssertTrue(c.isOpen(progress, today: day(3), calendar: utc))
        XCTAssertFalse(c.isOpen(progress, today: day(4), calendar: utc))
    }

    func testPresetsEndOnSunday() {
        // 3 June 2026 is a Wednesday.
        XCTAssertEqual(Challenge.presets(today: day(3), calendar: utc)[0].to, "2026-06-07")
        XCTAssertEqual(Challenge.presets(today: day(7), calendar: utc)[0].to, "2026-06-07")
        // Only the weekend counts, even when it is started earlier.
        XCTAssertEqual(Challenge.presets(today: day(3), calendar: utc)[0].from, "2026-06-06")
        XCTAssertEqual(Challenge.presets(today: day(7), calendar: utc)[0].from, "2026-06-07")
    }

    func testBadges() {
        let week = Dictionary(uniqueKeysWithValues: (1...7).map { ($0, 60) })
        let books = [BookInfo(pages: 600, genre: .mystery, finishes: [day(2)]), BookInfo(genre: .mystery, finishes: [day(5)])]
        let badges = Badge.all(stats(week), books: books)
        let earned = Set(badges.filter(\.isEarned).map(\.kind))
        // 6 and 7 June are a weekend with 120 pages.
        XCTAssertEqual(earned, [.firstFinish, .sevenDays, .weekend, .mysteryMonth, .chunkster])
        XCTAssertEqual(badges.first { $0.kind == .explorer }?.done, 1)
        XCTAssertTrue(Badge.all(stats([:]), books: []).allSatisfy { !$0.isEarned })
    }

    func testSettingsKeepChallengesAndOldOnesStillLoad() throws {
        var s = ReadingSettings()
        s.challenges = [challenge(.genre, 2, genre: .fantasy)]
        XCTAssertEqual(try JSONDecoder().decode(ReadingSettings.self, from: JSONEncoder().encode(s)), s)
        XCTAssertEqual(try JSONDecoder().decode(ReadingSettings.self, from: Data("{}".utf8)).challenges, [])
    }
}

final class AudiobookTests: XCTestCase {
    func testDecodesAudible() throws {
        let json = #"{"products":[{"asin":"A","title":"Middlemarch","authors":[{"name":"George Eliot"}],"runtime_length_min":2138,"product_images":{"500":"https://x/a.jpg"},"release_date":"2011-03-17","category_ladders":[{"ladder":[{"name":"Literature & Fiction"},{"name":"Classics"}]}]},{"asin":"B","title":"Podcast"}]}"#
        let books = try Audible.decode(Data(json.utf8))
        XCTAssertEqual(books.count, 1)
        XCTAssertEqual(books[0].audioMinutes, 2138)
        XCTAssertEqual(books[0].year, 2011)
        XCTAssertEqual(books[0].genre, .classics)
        XCTAssertTrue(books[0].isAudio)
        let draft = BookDraft(books[0])
        XCTAssertEqual(draft.format, .audio)
        XCTAssertEqual(draft.audioLength, 2138 * 60)
    }

    func testDecodesAudnexusWithTheLengthAsText() throws {
        let json = #"[{"asin":"A","title":"Emma","authors":[{"name":"Jane Austen"}],"runtimeLengthMin":"885","image":"https://x/e.jpg"}]"#
        XCTAssertEqual(try Audible.decodeNexus(Data(json.utf8))[0].audioMinutes, 885)
    }

    @MainActor
    func testAnImportedRecordingMustMatch() {
        let found = FoundBook(id: "a", title: "Dracula (Unabridged)", author: "Bram Stoker", pages: 0, audioMinutes: 900)
        XCTAssertTrue(BookDetails.matches(found, title: "Dracula", author: "Bram Stoker"))
        XCTAssertFalse(BookDetails.matches(found, title: "Dracula", author: "Jane Austen"))
        XCTAssertFalse(BookDetails.matches(found, title: "Dracula's Guest", author: "Bram Stoker"))
    }

    @MainActor
    func testSearchShowsAudiobooksBesideBooksAndSearchesAnIsbnByItsTitle() async {
        var asked: [String] = []
        let printed = FoundBook(id: "p", title: "Emma", author: "Jane Austen", pages: 400)
        let heard = FoundBook(id: "a", title: "Emma", author: "Jane Austen", pages: 0, audioMinutes: 885)
        let search = BookSearch(pause: .zero, find: { _ in [printed] }, listen: { asked.append($0); return [heard] })
        await search.run("9780141439587")
        XCTAssertEqual(asked, ["Emma Jane Austen"])
        XCTAssertEqual(search.results, [printed])
        XCTAssertEqual(search.audiobooks, [heard])
    }

    func testGenreGuess() {
        XCTAssertEqual(Genre.guess(["Fiction", "Science fiction"]), .scifi)
        XCTAssertEqual(Genre.guess(["Detective and mystery stories", "Crime", "History"]), .mystery)
        XCTAssertNil(Genre.guess(["Fiction"]))
    }
}

final class TogetherTests: XCTestCase {
    func testOnlyTheCodeOpensWhatWasSealed() throws {
        let code = GroupCode()
        XCTAssertEqual(GroupCode("Read with me, paste this: \(code.text)"), code)
        XCTAssertNil(GroupCode("hello"))
        let profile = Profile(member: "m", name: "Sam", updated: day(1), day: "2026-06-01", streak: 3)
        let sealed = try code.seal(profile)
        XCTAssertEqual(code.open(sealed), profile)
        XCTAssertNil(GroupCode().open(sealed))
        XCTAssertNotEqual(code.room, GroupCode().room)
        XCTAssertFalse(code.room.contains(code.text))
    }

    @MainActor
    func testSwitchedOffThingsStayPrivate() throws {
        let container = try ModelContainer(for: Book.self, ReadingEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let book = Book(title: "Emma", author: "Jane Austen", totalPages: 400, color: .teal)
        context.insert(book)
        context.insert(ReadingEntry(date: day(3), pages: 12, seconds: 0, note: "secret", book: book))
        try context.save()
        var saved = TogetherStore.Saved()
        let all = TogetherStore.profile(saved, context: context, settings: ReadingSettings(), now: day(3), calendar: utc)
        XCTAssertEqual(all.bookTitle, "Emma")
        XCTAssertEqual(all.weekPages, 12)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(all), as: UTF8.self).contains("secret"))
        saved.sharesBook = false
        saved.sharesPicture = false
        saved.sharesStreak = false
        let less = TogetherStore.profile(saved, context: context, settings: ReadingSettings(), now: day(3), calendar: utc)
        XCTAssertNil(less.bookTitle)
        XCTAssertNil(less.total)
        XCTAssertNil(less.streak)
        XCTAssertNil(less.companion)
    }
}

final class TogetherNewsTests: XCTestCase {
    /// The Android app tests the same code and the same locked text, so the two can read each other.
    func testReadsWhatAnotherPhoneWrote() throws {
        let code = try XCTUnwrap(GroupCode("Join with this: AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"))
        XCTAssertEqual(code.room, "0db2e0a173c2a4b2c08c7108a0a3a6aa")
        let locked = try XCTUnwrap(Data(base64Encoded: "AAECAwQFBgcICQoLPCC7fqiHp2mve7ep3NhaQaP06VWdHn1GGEWk63xLLJIjZd6YzrV3/FaeX9W4tRgI3mlQvXTjj/od80tgOtnVzMIM9Ez+4RBMLGWIQs+tbYBd77sRVFlzE4DRvu4dhtzjv4t73IQaszj3eByIaFdHUotFTovBrkz0Kd1t7aCAB2DSIWij0PXncyqFKdVY+HbiDsTRBQUho3q8c8hVjrudgva1pDXLuqETxkHx2v3h88/1obgAsYtR9gSxpecwsMSHdiKo1i3/taZbOaHEgGHq+bxS2FRTdd6WFOK4/WEzrZdxAe6P3hAxFWJ3iDiFbFBxiuHcFPlDq583EEURqaZi+jahl+L+vyZKVeVSN5kYFir42qW55fijlVF0FnNjkJhxISGwapbl7HbmHgB6OruS5rTqeSos7Ls1ohE/fv4facnr5ApF/wVa04PCWQx98XkD53/1vrwstTp5k0hWvYE1onUP277wMQG4ApWEAbWZQgrimHoVh59nsr3fFKehe3kQw+K2tvJ1uqjEA9xFHjtvq8IpHtrrSTyzHyr+dmHGmT9qLTYCt7g/FYKC/DSelMPAIBY5H9ZgRCBF1ltKtSj3P4jQQw=="))
        let profile = try XCTUnwrap(code.open(locked))
        XCTAssertEqual(profile.name, "Ana")
        XCTAssertEqual(profile.events?.first?.title, "Emma")
        XCTAssertEqual(profile.reads?["b"]?.notes.first?.at, 0.25)
        XCTAssertEqual(code.open(try code.seal(profile)), profile)
    }

    @MainActor
    func testWhatAnOlderVersionSavedIsKept() throws {
        let old = #"{"code":"abc","member":"m","name":"Sam","sharesPicture":false,"sharesStreak":true,"sharesBook":true,"sharesChallenges":true,"cheers":{},"friends":[]}"#
        let saved = try JSONDecoder().decode(TogetherStore.Saved.self, from: Data(old.utf8))
        XCTAssertEqual(saved.code, "abc")
        XCTAssertEqual(saved.name, "Sam")
        XCTAssertFalse(saved.sharesPicture)
        XCTAssertTrue(saved.sharesFinished)
    }

    @MainActor
    func testPairStreakNeedsBoth() {
        let calendar = Calendar.current
        let today = calendar.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 12))!
        let days = (0..<4).map { Stats.dayKey(calendar.date(byAdding: .day, value: -$0, to: today)!, calendar) }
        XCTAssertEqual(TogetherStore.pairStreak(days, days, today: today), 4)
        XCTAssertEqual(TogetherStore.pairStreak(days, Array(days.dropFirst()), today: today), 3, "Today may still happen")
        XCTAssertEqual(TogetherStore.pairStreak(days, [days[2]], today: today), 0)
    }
}

final class CoverSearchTests: XCTestCase {
    @MainActor
    func testSeriesAndSubtitlesAreLeftOutOfSearches() {
        XCTAssertEqual(BookDetails.plainTitle("Dune (Dune, #1)"), "Dune")
        XCTAssertEqual(BookDetails.plainTitle("Sapiens: A Brief History of Humankind"), "Sapiens")
        XCTAssertEqual(BookDetails.plainTitle("Emma"), "Emma")
    }
}

final class PercentAndLanguageTests: XCTestCase {
    func testPercentAndPagesAgree() {
        for total in [100, 101, 333, 904] {
            for percent in 0...100 { XCTAssertEqual(Percent.of(Percent.page(percent, of: total), total), percent, "\(percent)% of \(total)") }
        }
        XCTAssertEqual(Percent.page(100, of: 37), 37)
        XCTAssertEqual(Percent.of(10, 0), 0)
    }

    func testLanguageFiltersSearchesButNotISBNs() {
        func query(_ text: String, _ language: SearchLanguage) -> String {
            GoogleBooks.request(text, key: "", bundleID: nil, language: language).url?.query ?? ""
        }
        XCTAssertTrue(query("emma", .english).contains("langRestrict=en"))
        XCTAssertFalse(query("isbn:9780141439587", .english).contains("langRestrict"))
        XCTAssertFalse(query("emma", .any).contains("langRestrict"))
        let books = [FoundBook(id: "a", title: "A", author: "", pages: 0, language: "german"), FoundBook(id: "b", title: "B", author: "", pages: 0)]
        XCTAssertEqual(SearchLanguage.english.filter(books).map(\.id), ["b"])
        XCTAssertEqual(SearchLanguage.any.filter(books).count, 2)
    }
}

final class MilestoneTests: XCTestCase {
    func testAnimalsAreEarnedByReadingWithSomeone() {
        let day = "2026-12-01"
        var friend = Profile(member: "a", name: "A", updated: Date(), day: day)
        func earned(_ friends: [Profile], finished: [String] = [], weeks: Int = 0) -> Set<Companion> {
            Milestones.earned(me: "me", friends: friends, reactions: [:], buddies: [], reads: [:], myDays: [], finished: finished,
                              goalWeeks: weeks, today: Date())
        }
        XCTAssertEqual(earned([], weeks: 9), [])
        XCTAssertEqual(earned([friend]), [.meerkat])
        friend.events = [.init(id: "f", kind: .finished, date: Date(), title: "Emma")]
        XCTAssertEqual(earned([friend], finished: ["emma"], weeks: 4), [.meerkat, .chameleon, .pangolin, .okapi])
        XCTAssertFalse(Companion.meerkat.isUnlocked(fullDays: 999, longestStreak: 999, books: 999))
    }
}
