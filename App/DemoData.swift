import Foundation
import SwiftData

@MainActor
enum DemoData {
    static func fill() {
        let context = Store.container.mainContext
        let calendar = Calendar.current
        let now = Date()
        func day(_ back: Int, _ minute: Int = 0) -> Date {
            let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -back, to: now) ?? now)
            return back == 0 ? now.addingTimeInterval(Double(minute - 60)) : start.addingTimeInterval(20 * 3600 + Double(minute * 60))
        }
        let main = Book(title: "Middlemarch", author: "George Eliot", totalPages: 904, currentPage: 392, color: .tomato)
        main.targetDate = calendar.date(byAdding: .day, value: 20, to: now)
        let moon = Book(title: "The Moonstone", author: "Wilkie Collins", totalPages: 528, currentPage: 375, color: .teal)
        moon.addedAt = now.addingTimeInterval(-1000)
        let next = Book(title: "Persuasion", author: "Jane Austen", totalPages: 249, color: .blue, status: .wantToRead)
        let audio = Book(title: "North and South", author: "Elizabeth Gaskell", totalPages: 0, color: .plum)
        audio.format = .audio
        audio.audioLength = 18 * 3600 + 25 * 60
        audio.audioPosition = 6 * 3600 + 40 * 60
        audio.speed = 1.25
        audio.addedAt = now.addingTimeInterval(-2000)
        [main, moon, next, audio].forEach(context.insert)

        let done: [(String, String, Int, CoverColor)] = [
            ("Emma", "Jane Austen", 474, .teal), ("Dracula", "Bram Stoker", 418, .tomato), ("Walden", "H. D. Thoreau", 352, .ink),
            ("Villette", "Charlotte Brontë", 573, .blue), ("Cranford", "Elizabeth Gaskell", 257, .pink), ("Kim", "Rudyard Kipling", 366, .green),
            ("Silas Marner", "George Eliot", 221, .amber), ("Jane Eyre", "Charlotte Brontë", 532, .plum)]
        for (i, b) in done.enumerated() {
            let book = Book(title: b.0, author: b.1, totalPages: b.2, currentPage: b.2, color: b.3, status: .finished)
            book.finishedAt = day(i * 3)
            book.addedAt = day(60 + i)
            book.rating = [5, 4, 3.5, 4.5, 4, 3, 4, 5][i]
            context.insert(book)
        }
        let amounts = [(14, 18), (20, 12), (30, 25), (0, 0), (26, 30), (35, 20), (12, 18), (22, 28), (50, 0), (8, 30), (24, 26)]
        for (back, a) in amounts.enumerated() {
            if a.0 > 0 { context.insert(ReadingEntry(date: day(back, 0), pages: a.0, seconds: a.0 * 85, book: moon)) }
            if a.1 > 0 { context.insert(ReadingEntry(date: day(back, 30), pages: a.1, seconds: a.1 * 85, book: main)) }
        }
        if let emma = try? context.fetch(FetchDescriptor<Book>(predicate: #Predicate { $0.title == "Emma" })).first {
            emma.review = "Funnier every time."
            emma.pastFinishes = [day(500)]
            let quote = ReadingEntry(date: day(1, 45), pages: 0, seconds: 0, note: "I may have lost my heart, but not my self-control.", book: emma)
            quote.isQuote = true
            quote.quotePage = 212
            context.insert(quote)
        }
        main.genre = .classics
        moon.genre = .mystery
        try? context.save()

        var s = ReadingSettings()
        s.pagesGoal = 50
        if Demo.isUnlocked { s.unlocked = Set(Companion.allCases.map(\.rawValue)) }
        s.yearGoal = 24
        s.currentBookID = Demo.isAudio ? audio.id : main.id
        s.restDays = [Stats.dayKey(day(3), calendar)]
        if let raw = UserDefaults.standard.string(forKey: "companion"), let c = Companion(rawValue: raw) { s.companion = c }
        s.challenges = Challenge.presets(today: now)
        SettingsStore.shared.value = s
    }
}
