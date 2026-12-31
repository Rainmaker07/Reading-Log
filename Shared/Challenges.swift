import Foundation

/// A short goal with a start and an end.
struct Challenge: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case pages, minutes, books, genre
        /// Days in a row with the daily goal met.
        case run
        /// One long book.
        case chunk
    }

    var id = UUID()
    var name: String
    var kind: Kind
    var amount: Int
    var genre: Genre?
    /// The first and last day that count.
    var from: String
    var to: String

    static let chunkPages = 500

    var picture: [IconLayer] {
        switch kind {
        case .pages: Icons.mug
        case .minutes: Icons.flame
        case .run: Icons.flame
        case .chunk, .books: Icons.tome
        case .genre: genre == .mystery ? Icons.glass : genre?.picture ?? Icons.glass
        }
    }
    var color: CoverColor {
        switch kind {
        case .pages: .blue
        case .minutes: .amber
        case .run: .tomato
        case .books: .teal
        case .chunk: .green
        case .genre: .plum
        }
    }
    var summary: String {
        switch kind {
        case .pages: "Read \(amount.of("page"))"
        case .minutes: "Read or listen for \(amount.of("minute"))"
        case .books: "Finish \(amount.of("book"))"
        case .genre: "Finish \(amount.of("\(genre?.title.lowercased() ?? "genre") book"))"
        case .run: "Meet your goal \(amount.of("day")) in a row"
        case .chunk: "Finish a book over \(Self.chunkPages) pages"
        }
    }

    struct Progress: Equatable {
        var done: Int
        var total: Int
        /// The day it was met.
        var completed: Date?
        var fraction: Double { completed != nil ? 1 : min(1, Double(done) / Double(max(1, total))) }
    }

    func isOpen(_ progress: Progress, today: Date, calendar: Calendar = .current) -> Bool {
        progress.completed == nil && Stats.dayKey(today, calendar) <= to
    }

    func progress(_ stats: Stats, books: [BookInfo]) -> Progress {
        let calendar = stats.calendar
        guard let start = Stats.day(from, calendar), let last = Stats.day(to, calendar), start <= last else {
            return Progress(done: 0, total: amount)
        }
        let end = Stats.nextDay(after: last, calendar)
        var days: [Date] = []
        var day = start
        while day < end { days.append(day); day = Stats.nextDay(after: day, calendar) }

        switch kind {
        case .pages, .minutes:
            var sum = 0
            var completed: Date?
            for day in days {
                sum += stats.entries(on: day).reduce(0) { $0 + (kind == .pages ? $1.pages : $1.seconds) }
                if completed == nil, (kind == .pages ? sum : sum / 60) >= amount { completed = day }
            }
            return Progress(done: kind == .pages ? sum : sum / 60, total: amount, completed: completed)
        case .run:
            var run = 0, best = 0
            var completed: Date?
            for day in days {
                if stats.fraction(on: day) >= 1 { run += 1 } else if !stats.isRestDay(day) { run = 0 }
                best = max(best, run)
                if completed == nil, run >= amount { completed = day }
            }
            return Progress(done: completed == nil ? run : best, total: amount, completed: completed)
        case .books, .genre:
            let finishes = books.filter { kind == .books || $0.genre == genre }
                .flatMap(\.finishes).filter { $0 >= start && $0 < end }.sorted()
            return Progress(done: finishes.count, total: amount, completed: finishes.count >= amount ? finishes[max(0, amount - 1)] : nil)
        case .chunk:
            let long = books.filter { $0.pages >= Self.chunkPages }
            let finished = long.flatMap { book in book.finishes.map { (date: $0, pages: book.pages) } }
                .filter { $0.date >= start && $0.date < end }.min { $0.date < $1.date }
            if let finished { return Progress(done: finished.pages, total: finished.pages, completed: finished.date) }
            let furthest = long.filter(\.isReading).max { $0.page < $1.page }
            return Progress(done: furthest?.page ?? 0, total: furthest?.pages ?? Self.chunkPages)
        }
    }

    func count(_ progress: Progress) -> String {
        switch kind {
        case .pages: "\(progress.done) of \(progress.total.of("page"))"
        case .minutes: "\(progress.done) of \(progress.total.of("minute"))"
        case .run: "\(progress.done) of \(progress.total.of("day"))"
        case .books, .genre: "\(progress.done) of \(progress.total.of("book"))"
        case .chunk: "\(progress.done) of \(progress.total.of("page"))"
        }
    }

    // MARK: Ready-made ones

    private static func make(_ name: String, _ kind: Kind, _ amount: Int, genre: Genre? = nil,
                             from today: Date, to end: Date, _ calendar: Calendar) -> Challenge {
        Challenge(name: name, kind: kind, amount: amount, genre: genre,
                  from: Stats.dayKey(today, calendar), to: Stats.dayKey(end, calendar))
    }

    static func presets(today: Date, calendar: Calendar = .current) -> [Challenge] {
        func later(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }
        // Weekdays count from Sunday, which is 1.
        let weekday = calendar.component(.weekday, from: today)
        let toSunday = (8 - weekday) % 7
        // Only the weekend counts, whenever it is started.
        let toSaturday = weekday == 1 ? 0 : 7 - weekday
        return [
            make("Weekend binge", .pages, 100, from: later(toSaturday), to: later(toSunday), calendar),
            make("Seven-day run", .run, 7, from: today, to: later(13), calendar),
            make("Chunkster", .chunk, 1, from: today, to: later(60), calendar),
            make("Mystery month", .genre, 2, genre: .mystery, from: today, to: later(30), calendar),
        ]
    }
}

/// What challenges and badges need to know about a book.
struct BookInfo: Equatable {
    var pages = 0
    var page = 0
    var isReading = false
    var genre: Genre?
    /// Finishes since it was added, so imported history earns nothing.
    var finishes: [Date] = []
}

extension BookInfo {
    init(_ book: Book, calendar: Calendar = .current) {
        let added = calendar.startOfDay(for: book.addedAt)
        self.init(pages: book.isAudio ? 0 : book.totalPages, page: book.currentPage, isReading: book.status == .reading,
                  genre: book.genre, finishes: book.finishes.filter { $0 >= added })
    }
}

/// The lasting awards on the badge shelf, worked out from the log.
struct Badge: Identifiable, Equatable {
    enum Kind: String, CaseIterable { case firstFinish, sevenDays, tenHours, weekend, threeBooks, mysteryMonth, chunkster, explorer }

    var kind: Kind
    var done: Int
    var total: Int
    var id: String { kind.rawValue }
    var isEarned: Bool { done >= total }

    var name: String {
        switch kind {
        case .firstFinish: "First finish"
        case .sevenDays: "Seven-day run"
        case .tenHours: "10 hours"
        case .weekend: "Weekend binge"
        case .threeBooks: "3 books"
        case .mysteryMonth: "Mystery month"
        case .chunkster: "Chunkster"
        case .explorer: "Genre explorer"
        }
    }
    var how: String {
        switch kind {
        case .firstFinish: "Finish a book."
        case .sevenDays: "Meet your daily goal seven days in a row."
        case .tenHours: "Read or listen for ten hours."
        case .weekend: "Read 100 pages over one weekend."
        case .threeBooks: "Finish three books."
        case .mysteryMonth: "Finish two mysteries in one month."
        case .chunkster: "Finish a book over \(Challenge.chunkPages) pages."
        case .explorer: "Finish books from five different genres."
        }
    }
    var color: CoverColor {
        switch kind {
        case .firstFinish: .amber
        case .sevenDays: .tomato
        case .tenHours: .teal
        case .weekend: .blue
        case .threeBooks: .pink
        case .mysteryMonth: .plum
        case .chunkster: .green
        case .explorer: .amber
        }
    }
    var picture: [IconLayer] {
        switch kind {
        case .firstFinish: Icons.book
        case .sevenDays: Icons.fire
        case .tenHours: Icons.phones
        case .weekend: Icons.cup
        case .threeBooks: Icons.stack
        case .mysteryMonth: Icons.lens
        case .chunkster: Icons.thick
        case .explorer: Icons.compass
        }
    }

    static func all(_ stats: Stats, books: [BookInfo]) -> [Badge] {
        let calendar = stats.calendar
        let finishes = books.flatMap(\.finishes)

        var run = 0, best = 0, seconds = 0
        var weekends: [Date: Int] = [:]
        var previous: Date?
        for day in stats.readDays.sorted() {
            let entries = stats.entries(on: day)
            seconds += entries.reduce(0) { $0 + $1.seconds }
            // Rest days between two full days keep a run going.
            if var gap = previous {
                gap = Stats.nextDay(after: gap, calendar)
                while gap < day { if !stats.isRestDay(gap) { run = 0 }; gap = Stats.nextDay(after: gap, calendar) }
            }
            previous = day
            run = stats.fraction(on: day) >= 1 ? run + 1 : stats.isRestDay(day) ? run : 0
            best = max(best, run)
            let weekday = calendar.component(.weekday, from: day)
            if weekday == 7 || weekday == 1,
               let saturday = calendar.date(byAdding: .day, value: weekday == 7 ? 0 : -1, to: day) {
                weekends[calendar.startOfDay(for: saturday), default: 0] += entries.reduce(0) { $0 + $1.pages }
            }
        }
        let mysteries = Dictionary(grouping: books.filter { $0.genre == .mystery }.flatMap(\.finishes)) {
            calendar.dateInterval(of: .month, for: $0)?.start ?? $0
        }
        let genres = Set(books.filter { !$0.finishes.isEmpty }.compactMap(\.genre))
        let longest = books.filter { $0.pages >= Challenge.chunkPages }
        let chunk: (Int, Int) = longest.contains { !$0.finishes.isEmpty } ? (1, 1)
            : longest.filter(\.isReading).max { $0.page < $1.page }.map { ($0.page, $0.pages) } ?? (0, Challenge.chunkPages)

        let values: [Kind: (Int, Int)] = [
            .firstFinish: (min(1, finishes.count), 1), .sevenDays: (min(7, best), 7), .tenHours: (min(10, seconds / 3600), 10),
            .weekend: (min(100, weekends.values.max() ?? 0), 100), .threeBooks: (min(3, finishes.count), 3),
            .mysteryMonth: (min(2, mysteries.values.map(\.count).max() ?? 0), 2), .chunkster: chunk,
            .explorer: (min(5, genres.count), 5),
        ]
        return Kind.allCases.map { Badge(kind: $0, done: values[$0]?.0 ?? 0, total: values[$0]?.1 ?? 1) }
    }
}
