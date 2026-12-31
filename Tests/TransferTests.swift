import XCTest
import SwiftData
@testable import ReadingLog

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

final class ImportTests: XCTestCase {
    func testReadsQuotesCommasAndLineBreaks() {
        let rows = CSV.split("\u{FEFF}a,b\r\n\"x, \"\"y\"\"\",\"one\ntwo\"\r\nlast,")
        XCTAssertEqual(rows, [["a", "b"], ["x, \"y\"", "one\ntwo"], ["last", ""]])
        XCTAssertEqual(CSV("").rows.count, 0)
    }

    private let goodreads = """
    Book Id,Title,Author,Author l-f,Additional Authors,ISBN,ISBN13,My Rating,Average Rating,Publisher,Binding,Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Bookshelves with positions,Exclusive Shelf,My Review,Spoiler,Private Notes,Read Count,Owned Copies
    1,"Dune (Dune, #1)",Frank  Herbert,"Herbert, Frank",,="0441172717",="9780441172719",5,4.27,Ace,Paperback,687,2019,1965,2024/03/09,2024/01/02,,,read,"Loved it.<br/>Twice &amp; again",,,1,0
    2,Emma,Jane Austen,"Austen, Jane",,="",="",0,4.0,,Audible Audio,,,1815,,2024/02/02,,,currently-reading,,,,1,0
    3,Kim,Rudyard Kipling,"Kipling, Rudyard",,="",="",0,3.7,,Hardcover,366,,1901,,2024/02/03,,,to-read,,,,0,0
    4,Ulysses,James Joyce,"Joyce, James",,="",="",1,3.7,,Hardcover,783,,1922,,2024/02/03,did-not-finish,,did-not-finish,,,,0,0
    5,Walden,Henry David Thoreau,"Thoreau, Henry",,="",="",3,3.7,,Hardcover,352,,1854,,2020/02/03,,,read,,,,1,0
    """

    func testGoodreads() throws {
        let books = try BookImport(goodreads, calendar: utc)
        XCTAssertEqual(books.source, "Goodreads")
        XCTAssertEqual(books.unfinished, 1)
        XCTAssertEqual(books.items.map(\.status), [.finished, .reading, .wantToRead, .finished])
        let dune = books.items[0]
        XCTAssertEqual(dune.isbn, "9780441172719")
        XCTAssertEqual(dune.author, "Frank Herbert")
        XCTAssertEqual(dune.pages, 687)
        XCTAssertEqual(dune.rating, 5)
        XCTAssertEqual(dune.review, "Loved it.\nTwice & again")
        XCTAssertEqual(dune.finishes, [at(2024, 3, 9)])
        XCTAssertTrue(books.items[1].isAudio)
        XCTAssertNil(books.items[1].isbn)
        XCTAssertEqual(books.items[3].finishes, [], "Read, but nobody knows when")
    }

    func testStoryGraph() throws {
        let books = try BookImport("""
        Title,Authors,Contributors,ISBN/UID,Format,Read Status,Date Added,Last Date Read,Dates Read,Read Count,Moods,Pace,Character- or Plot-Driven?,Star Rating,Review,Content Warnings,Tags,Owned?
        Emma,"Jane Austen, Someone Else",,9780141439587,paperback,read,2023/01/01,2024/05/06,"2020/01/02-2020/02/03, 2024/05/01-2024/05/06",2,,,,4.25,<div>Sharp</div>,,,No
        Dracula,Bram Stoker,,9780141439846,audio,to-read,2023/01/01,,,0,,,,,,,,No
        Ulysses,James Joyce,,,hardcover,did-not-finish,2023/01/01,,,0,,,,,,,,No
        Kim,Rudyard Kipling,,,hardcover,read,2023/01/01,2022/07,,1,,,,,,,,No
        """, calendar: utc)
        XCTAssertEqual(books.source, "StoryGraph")
        XCTAssertEqual(books.items.map(\.title), ["Emma", "Dracula", "Kim"])
        XCTAssertEqual(books.items[0].finishes, [at(2020, 2, 3), at(2024, 5, 6)])
        XCTAssertEqual(books.items[0].author, "Jane Austen")
        XCTAssertEqual(books.items[0].rating, 4.25)
        XCTAssertEqual(books.items[0].review, "Sharp")
        XCTAssertTrue(books.items[1].isAudio)
        XCTAssertEqual(books.items[2].finishes, [at(2022, 7, 1)])
        XCTAssertEqual(books.unfinished, 1)
    }

    func testTheSameBookWrittenDifferentlyIsTakenOnce() {
        var shelf = BookImport.Shelf()
        XCTAssertTrue(shelf.add("The Hobbit (Middle-earth, #0)", "J.R.R. Tolkien", isbn: nil))
        XCTAssertFalse(shelf.add("The Hobbit", "J. R. R. Tolkien", isbn: "9780261102217"))
        XCTAssertFalse(shelf.add("There and Back Again", "Tolkien", isbn: "9780261102217"), "The same ISBN")
        XCTAssertTrue(shelf.add("Sapiens: A Brief History", "Yuval Noah Harari", isbn: nil))
        XCTAssertFalse(shelf.add("Sapiens", "Yuval Noah Harari", isbn: nil))
        XCTAssertTrue(shelf.add("Emma", "Jane Austen", isbn: nil))
        XCTAssertFalse(shelf.add("Emma: A Novel", "Jane Austen", isbn: nil))
        XCTAssertTrue(shelf.add("Star Wars: Thrawn", "Timothy Zahn", isbn: nil))
        XCTAssertTrue(shelf.add("Star Wars: Outbound Flight", "Timothy Zahn", isbn: nil))
    }

    func testOtherFilesAreRefused() {
        XCTAssertThrowsError(try BookImport("name,price\nMilk,2"))
        XCTAssertThrowsError(try BookImport(""))
    }

    @MainActor
    func testAddingTwiceAddsNothingNew() throws {
        let container = try ModelContainer(for: Book.self, ReadingEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        context.insert(Book(title: "Dune", author: "Frank Herbert", totalPages: 600, color: .teal))
        let books = try BookImport(goodreads, calendar: utc)
        let new = books.new(in: context)
        XCTAssertEqual(new.map(\.title), ["Emma", "Kim", "Walden"], "Dune is there already, without its series")
        XCTAssertTrue(BookImport.add(new, to: context))
        XCTAssertEqual(books.new(in: context), [])
        let all = try context.fetch(FetchDescriptor<Book>())
        XCTAssertEqual(all.count, 4)
        XCTAssertEqual(all.finishedHere(), 0, "Older reads must not unlock pictures")
        XCTAssertEqual(all.first { $0.title == "Walden" }?.progress, 1)
        XCTAssertEqual(all.filter(\.needsDetails).count, 3)
    }

    @MainActor
    func testImportedRereadsKeepEveryYear() throws {
        let container = try ModelContainer(for: Book.self, ReadingEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        XCTAssertTrue(BookImport.add([.init(title: "Emma", author: "", finishes: [at(2020, 2, 3), at(2024, 5, 6), at(2024, 5, 6)])], to: context))
        let books = try context.fetch(FetchDescriptor<Book>())
        XCTAssertEqual(books.finished(inYearOf: at(2020, 6, 1), calendar: utc).count, 1)
        XCTAssertEqual(books.finished(inYearOf: at(2024, 6, 1), calendar: utc).count, 1)
    }
}

@MainActor
final class BackupTests: XCTestCase {
    private var before = ReadingSettings()
    override func setUp() async throws { before = SettingsStore.shared.value }
    override func tearDown() async throws { SettingsStore.shared.value = before }

    private func emptyLog() throws -> ModelContainer {
        try ModelContainer(for: Book.self, ReadingEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testEverythingComesBack() throws {
        let old = try emptyLog()
        let emma = Book(title: "Emma", author: "Jane Austen", totalPages: 474, currentPage: 20, color: .plum)
        emma.coverData = Data([1, 2, 3])
        emma.pastFinishes = [at(2020, 1, 1), at(2022, 1, 1)]
        emma.rereadFrom = at(2025, 1, 1)
        emma.rating = 4.5
        emma.review = "“Sharp”\nand funny"
        old.mainContext.insert(emma)
        ReadingActions.log(in: old.mainContext, settings: .shared, book: emma, pages: 20, seconds: 900, date: at(2025, 2, 1))
        ReadingActions.log(in: old.mainContext, settings: .shared, book: emma, pages: 0, seconds: 0, note: "A line", isQuote: true, quotePage: 7)
        var settings = ReadingSettings()
        settings.changeGoal(from: "2026-06-09") { $0.pagesGoal = 45 }
        settings.companion = .owl
        let backup = try Backup(from: old.mainContext, settings: settings, now: at(2026, 6, 9))

        let new = try emptyLog()
        new.mainContext.insert(Book(title: "Gone after restoring", author: "", totalPages: 1, color: .teal))
        let copy = try Backup(backup.data())
        XCTAssertEqual(copy, backup)
        try copy.restore(in: new.mainContext, settings: .shared)
        XCTAssertEqual(SettingsStore.shared.value, settings)
        XCTAssertEqual(try Backup(from: new.mainContext, settings: settings, now: at(2026, 6, 9)), backup)
        let book = try XCTUnwrap(new.mainContext.fetch(FetchDescriptor<Book>()).first)
        XCTAssertEqual(book.title, "Emma")
        XCTAssertEqual(book.entries.count, 2)
        XCTAssertEqual(book.finishes.count, 2)
    }

    func testOtherFilesAreRefused() {
        for text in ["", "{}", "[1]", #"{"app":"Other","version":1}"#, #"{"app":"Reading Log","version":1}"#] {
            XCTAssertThrowsError(try Backup(Data(text.utf8))) { XCTAssertEqual($0 as? Backup.Problem, .notABackup) }
        }
        XCTAssertThrowsError(try Backup(Data(#"{"app":"Reading Log","version":99}"#.utf8))) { XCTAssertEqual($0 as? Backup.Problem, .tooNew) }
    }
}

final class ReminderTests: XCTestCase {
    private func times(_ now: Date, read: Bool = false, _ change: (inout ReadingSettings) -> Void = { _ in }) -> [Date] {
        var settings = ReadingSettings()
        change(&settings)
        return Reminders.times(after: now, at: 20 * 60, hasReadToday: read, settings: settings, calendar: utc)
    }

    func testTodayIsSkippedOnceYouHaveRead() {
        XCTAssertEqual(times(at(2026, 6, 9)).first, at(2026, 6, 9, 20))
        XCTAssertEqual(times(at(2026, 6, 9), read: true).first, at(2026, 6, 10, 20))
        XCTAssertEqual(times(at(2026, 6, 9, 21)).first, at(2026, 6, 10, 20))
        XCTAssertEqual(times(at(2026, 6, 9)).count, 14)
    }

    func testRestDaysStayQuiet() {
        // 9 June 2026 is a Tuesday.
        XCTAssertEqual(times(at(2026, 6, 9)) { $0.restWeekdays = [3] }.first, at(2026, 6, 10, 20))
        XCTAssertEqual(times(at(2026, 6, 9)) { $0.restDays = ["2026-06-09", "2026-06-10"] }.first, at(2026, 6, 11, 20))
        XCTAssertEqual(times(at(2026, 6, 9)) { $0.restWeekdays = Set(1...7) }, [])
    }
}

final class RecapTests: XCTestCase {
    private let june = DateInterval(start: at(2026, 6, 1, 0), end: at(2026, 7, 1, 0))

    func testAMonth() {
        let a = UUID(), b = UUID()
        var listened = EntryInfo(date: at(2026, 6, 4, 8), pages: 0, seconds: 3600, bookID: b, color: .plum)
        listened.isAudio = true
        let entries = [EntryInfo(date: at(2026, 5, 31, 23), pages: 500, seconds: 0, bookID: b, color: .teal),
                       EntryInfo(date: at(2026, 6, 2, 21), pages: 30, seconds: 1800, bookID: a, color: .teal),
                       EntryInfo(date: at(2026, 6, 3, 21), pages: 40, seconds: 2400, bookID: a, color: .teal), listened]
        let recap = Recap(Stats(entries: entries, settings: ReadingSettings(), calendar: utc), in: june, today: at(2026, 6, 10))
        XCTAssertEqual(recap.pages, 70)
        XCTAssertEqual(recap.readingSeconds, 4200)
        XCTAssertEqual(recap.listeningSeconds, 3600)
        XCTAssertEqual(recap.daysRead, 3)
        XCTAssertEqual(recap.daysInTime, 10)
        XCTAssertEqual(recap.longestStreak, 3)
        XCTAssertEqual(recap.fullDays, 3)
        XCTAssertEqual(recap.bestDay, .init(date: at(2026, 6, 3, 0), pages: 40, seconds: 2400))
        XCTAssertEqual(recap.favouriteTime, .evening)
        XCTAssertEqual(recap.topBookID, a)
        XCTAssertEqual(recap.books, [.init(id: a, pages: 70, seconds: 4200), .init(id: b, pages: 0, seconds: 3600)])
    }

    func testAnEmptyMonth() {
        let recap = Recap(Stats(entries: [], settings: ReadingSettings(), calendar: utc), in: june, today: at(2026, 8, 1))
        XCTAssertTrue(recap.isEmpty)
        XCTAssertEqual(recap.daysInTime, 30)
        XCTAssertNil(recap.bestDay)
        XCTAssertNil(recap.favouriteTime)
    }
}

final class CoverTests: XCTestCase {
    func testEditionsWithoutACoverAreLeftOut() {
        let json = #"{"entries":[{"covers":[12,13]},{"title":"None"},{"covers":[-1]},{"covers":[]},{"covers":[null]},{"covers":[14]}]}"#
        XCTAssertEqual(OpenLibrary.editionCovers(Data(json.utf8)), [12, 14])
        XCTAssertEqual(OpenLibrary.editionCovers(Data("oops".utf8)), [])
    }

    func testAPhotoIsMadeSmallEnoughToKeep() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 3000, height: 4000), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3000, height: 4000))
        }
        let small = try XCTUnwrap(CoverImages.shrink(try XCTUnwrap(photo.pngData())))
        let image = try XCTUnwrap(UIImage(data: small))
        XCTAssertEqual(image.size.height * image.scale, 1000)
        XCTAssertNil(CoverImages.shrink(Data("not a picture".utf8)))
    }
}
