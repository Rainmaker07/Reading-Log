import Foundation

struct EntryInfo: Equatable {
    var date: Date
    var pages: Int
    var seconds: Int
    var bookID: UUID?
    var color: CoverColor
    var isAudio = false
    /// The day it counts for, or empty to take it from the date.
    var day = ""

    /// Listening has no pages, so a page goal converts its minutes.
    static let listeningMinutesPerPage = 2.0

    func amount(_ goal: DailyGoal) -> Double {
        if goal.unit == .minutes { return Double(seconds) / 60 }
        if !isAudio { return Double(pages) }
        return goal.countListening ? Double(seconds) / 60 / Self.listeningMinutesPerPage : 0
    }
}

struct FillLayer: Identifiable, Equatable {
    var id: String
    var color: CoverColor
    /// Where the layer's top edge sits, 0 to 1.
    var top: Double
}

/// Pure calculations, kept away from storage so they can be tested.
struct Stats {
    let settings: ReadingSettings
    let calendar: Calendar
    /// Entries by the start of their day, oldest first.
    private let byDay: [Date: [EntryInfo]]

    init(entries: [EntryInfo], settings: ReadingSettings, calendar: Calendar = .current) {
        self.settings = settings
        self.calendar = calendar
        var known: [String: Date] = [:]
        byDay = Dictionary(grouping: entries.sorted { $0.date < $1.date }) { entry in
            if let day = known[entry.day] { return day }
            guard let day = Self.day(entry.day, calendar) else { return calendar.startOfDay(for: entry.date) }
            known[entry.day] = day
            return day
        }
    }

    var entries: [EntryInfo] { byDay.values.flatMap { $0 } }

    static func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The start of a day from its key.
    static func day(_ key: String, _ calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])).map(calendar.startOfDay)
    }

    /// The goal that day had at the time.
    func goal(on day: Date) -> DailyGoal {
        settings.goalHistory.isEmpty ? settings.goal : settings.goal(on: Self.dayKey(day, calendar))
    }

    func entries(on day: Date) -> [EntryInfo] {
        byDay[calendar.startOfDay(for: day)] ?? []
    }

    /// Whether something was read, which a note on its own is not.
    func hasRead(on day: Date) -> Bool {
        entries(on: day).contains { $0.pages > 0 || $0.seconds > 0 }
    }

    func total(on day: Date) -> Int {
        let goal = self.goal(on: day)
        return Int(entries(on: day).reduce(0) { $0 + $1.amount(goal) }.rounded(.down))
    }

    func fraction(on day: Date) -> Double {
        min(1, Double(total(on: day)) / Double(max(1, goal(on: day).amount)))
    }

    /// `running` is a session still under way, which goes on top.
    func layers(on day: Date, running: EntryInfo? = nil) -> [FillLayer] {
        let goal = self.goal(on: day)
        var order: [String] = []
        var sums: [String: (Double, CoverColor)] = [:]
        for e in entries(on: day) + (running.map { [$0] } ?? []) {
            let amount = e.amount(goal)
            guard amount > 0 else { continue }
            // Entries of deleted books keep their own colours.
            let key = e.bookID?.uuidString ?? "none\(e.color.rawValue)"
            if sums[key] == nil { order.append(key) }
            sums[key] = ((sums[key]?.0 ?? 0) + amount, e.color)
        }
        var running = 0.0
        return order.compactMap { key in
            guard let (sum, color) = sums[key] else { return nil }
            running += sum
            return FillLayer(id: key, color: color, top: min(1, running / Double(max(1, goal.amount))))
        }
    }

    var readDays: Set<Date> {
        Set(byDay.filter { $0.value.contains { $0.pages > 0 || $0.seconds > 0 } }.keys)
    }

    func isRestDay(_ day: Date) -> Bool {
        settings.restWeekdays.contains(calendar.component(.weekday, from: day))
            || settings.restDays.contains(Self.dayKey(day, calendar))
    }

    /// A day beaten this many times earns a streak saver, and this many can be held.
    static let daysToSaver = 3
    static let maxSavers = 2

    struct Streak: Equatable {
        var current = 0
        var longest = 0
        /// Missed days that a saver covered.
        var saved: Set<Date> = []
        var savers = 0
        /// Days beaten towards the next saver.
        var progress = 0
    }

    /// Days read in a row. Planned rest days neither count nor break it, today
    /// only counts once you have read, and a saver covers a missed day.
    func streakRun(today: Date) -> Streak {
        let read = readDays
        var run = Streak()
        guard var day = read.min() else { return run }
        let end = calendar.startOfDay(for: today)
        while day <= end {
            if read.contains(day) {
                run.current += 1
                run.longest = max(run.longest, run.current)
                let amount = goal(on: day).amount
                if total(on: day) > amount {
                    run.progress += 1
                    if run.progress == Self.daysToSaver {
                        run.progress = 0
                        run.savers = min(Self.maxSavers, run.savers + 1)
                    }
                }
            } else if day < end, !isRestDay(day), run.current > 0 {
                // Savers are only spent if they can cover the whole gap.
                if missedDays(from: day, until: end, read: read) <= run.savers {
                    run.savers -= 1
                    run.saved.insert(day)
                } else {
                    run.current = 0
                }
            }
            day = Self.nextDay(after: day, calendar)
        }
        return run
    }

    private func missedDays(from start: Date, until end: Date, read: Set<Date>) -> Int {
        var day = start, count = 0
        while day < end, !read.contains(day), count <= Self.maxSavers {
            if !isRestDay(day) { count += 1 }
            day = Self.nextDay(after: day, calendar)
        }
        return count
    }

    func streak(today: Date) -> Int { streakRun(today: today).current }

    func longestStreak(today: Date) -> Int { streakRun(today: today).longest }

    /// The total for each month of the year `date` is in, all counted the way the goal counts now.
    func monthTotals(inYearOf date: Date) -> [Int] {
        var sums = [Double](repeating: 0, count: calendar.range(of: .month, in: .year, for: date)?.count ?? 12)
        let year = calendar.dateInterval(of: .year, for: date) ?? DateInterval()
        for (day, entries) in byDay where day >= year.start && day < year.end {
            let month = calendar.component(.month, from: day) - 1
            guard sums.indices.contains(month) else { continue }
            sums[month] += entries.reduce(0) { $0 + $1.amount(settings.goal) }
        }
        return sums.map { Int($0) }
    }

    func fullDays() -> Int {
        byDay.keys.filter { fraction(on: $0) >= 1 }.count
    }

    /// The midnight that ends the day containing `date`.
    static func nextDay(after date: Date, _ calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: start).map(calendar.startOfDay) ?? start.addingTimeInterval(86_400)
    }

    /// Pages an hour, from sessions that recorded both.
    func pagesPerHour() -> Double? {
        let both = entries.filter { $0.pages > 0 && $0.seconds >= 60 }
        let seconds = both.reduce(0) { $0 + $1.seconds }
        guard seconds > 0 else { return nil }
        return Double(both.reduce(0) { $0 + $1.pages }) / Double(seconds) * 3600
    }

    static func pagesPerDay(left: Int, until target: Date, today: Date, calendar: Calendar) -> Int {
        let days = (calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                            to: calendar.startOfDay(for: target)).day ?? 0) + 1
        return Int((Double(left) / Double(max(1, days))).rounded(.up))
    }

    /// Books ahead of (positive) or behind an even pace through the year.
    static func pace(finished: Int, goal: Int, today: Date, calendar: Calendar) -> Int {
        let day = calendar.ordinality(of: .day, in: .year, for: today) ?? 1
        let length = calendar.range(of: .day, in: .year, for: today)?.count ?? 365
        return finished - Int((Double(goal) * Double(day) / Double(length)).rounded(.down))
    }

    /// How the year is going, said kindly.
    static func paceMessage(finished: Int, goal: Int, today: Date, calendar: Calendar) -> String {
        let pace = Self.pace(finished: finished, goal: goal, today: today, calendar: calendar)
        if finished >= goal { return "Goal met" }
        if pace == 0 { return "On pace" }
        return pace > 0 ? "\(pace) ahead" : "\((-pace).of("book")) to catch up"
    }

    /// Shares a whole number out in proportion, so the parts always add up to it.
    static func split(_ total: Int, by weights: [Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard sum > 0 else { return weights.indices.map { $0 == weights.count - 1 ? total : 0 } }
        var before = 0, given = 0
        return weights.map { weight in
            before += weight
            let upTo = Int(Double(total) * Double(before) / Double(sum))
            defer { given = upTo }
            return upTo - given
        }
    }
}
