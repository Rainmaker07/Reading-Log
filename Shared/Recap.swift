import Foundation

/// What a month or a year of reading came to.
struct Recap {
    struct Day: Equatable { var date: Date; var pages: Int; var seconds: Int }
    /// How much of one book was read in this time.
    struct BookTime: Equatable { var id: UUID; var pages: Int; var seconds: Int }
    enum TimeOfDay: String, CaseIterable {
        case morning, afternoon, evening, night

        init(hour: Int) {
            switch hour {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<22: self = .evening
            default: self = .night
            }
        }
    }

    let time: DateInterval
    let pages: Int
    let readingSeconds: Int
    let listeningSeconds: Int
    let daysRead: Int
    let daysInTime: Int
    let fullDays: Int
    let longestStreak: Int
    let bestDay: Day?
    let favouriteTime: TimeOfDay?
    /// The books read, the one that took the most reading first.
    let books: [BookTime]
    var topBookID: UUID? { books.first?.id }

    var isEmpty: Bool { daysRead == 0 }

    init(_ stats: Stats, in time: DateInterval, today: Date) {
        self.time = time
        let calendar = stats.calendar
        // A month that is still going only counts the days so far.
        let end = min(time.end, Stats.nextDay(after: today, calendar))
        let days = stats.readDays.filter { $0 >= time.start && $0 < time.end }.sorted()
        let entries = days.flatMap { stats.entries(on: $0) }
        pages = entries.reduce(0) { $0 + $1.pages }
        readingSeconds = entries.filter { !$0.isAudio }.reduce(0) { $0 + $1.seconds }
        listeningSeconds = entries.filter(\.isAudio).reduce(0) { $0 + $1.seconds }
        daysRead = days.count
        daysInTime = max(0, calendar.dateComponents([.day], from: time.start, to: end).day ?? 0)
        fullDays = days.filter { stats.fraction(on: $0) >= 1 }.count

        var run = 0, best = 0
        let saved = stats.streakRun(today: today).saved
        var day = time.start
        let read = Set(days)
        while day < end {
            if read.contains(day) { run += 1; best = max(best, run) } else if !stats.isRestDay(day), !saved.contains(day) { run = 0 }
            day = Stats.nextDay(after: day, calendar)
        }
        longestStreak = best

        /// Pages, with time counted as pages at two minutes each, so every kind of reading compares.
        func weight(_ e: EntryInfo) -> Double { e.pages > 0 ? Double(e.pages) : Double(e.seconds) / 120 }
        bestDay = days.map { day in (day, stats.entries(on: day)) }
            .max { a, b in a.1.reduce(0) { $0 + weight($1) } < b.1.reduce(0) { $0 + weight($1) } }
            .map { day, entries in Day(date: day, pages: entries.reduce(0) { $0 + $1.pages }, seconds: entries.reduce(0) { $0 + $1.seconds }) }

        var byTime: [TimeOfDay: Double] = [:], byBook: [UUID: (book: BookTime, weight: Double)] = [:]
        for e in entries {
            byTime[TimeOfDay(hour: calendar.component(.hour, from: e.date)), default: 0] += weight(e)
            if let id = e.bookID {
                var so = byBook[id] ?? (BookTime(id: id, pages: 0, seconds: 0), 0)
                so.book.pages += e.pages
                so.book.seconds += e.seconds
                so.weight += weight(e)
                byBook[id] = so
            }
        }
        favouriteTime = TimeOfDay.allCases.max { byTime[$0, default: 0] < byTime[$1, default: 0] }.flatMap { byTime[$0] == nil ? nil : $0 }
        books = byBook.values.sorted { ($0.weight, $0.book.id.uuidString) > ($1.weight, $1.book.id.uuidString) }.map(\.book)
    }
}
