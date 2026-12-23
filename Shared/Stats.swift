import Foundation

struct EntryInfo: Equatable {
    var date: Date
    var pages: Int
    var seconds: Int
    var bookID: UUID?
    var color: CoverColor
    var isAudio = false

    /// Listening has no pages, so a page goal converts its minutes.
    static let listeningMinutesPerPage = 2.0

    func amount(_ settings: ReadingSettings) -> Double {
        if settings.unit == .minutes { return Double(seconds) / 60 }
        if !isAudio { return Double(pages) }
        return settings.countListening ? Double(seconds) / 60 / Self.listeningMinutesPerPage : 0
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
    var entries: [EntryInfo]
    var settings: ReadingSettings
    var calendar: Calendar = .current

    static func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func entries(on day: Date) -> [EntryInfo] {
        entries.filter { calendar.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }

    func total(on day: Date) -> Int {
        Int(entries(on: day).reduce(0) { $0 + $1.amount(settings) }.rounded(.down))
    }

    func fraction(on day: Date) -> Double {
        min(1, Double(total(on: day)) / Double(max(1, settings.dailyGoal)))
    }

    func layers(on day: Date) -> [FillLayer] {
        var order: [String] = []
        var sums: [String: (Double, CoverColor)] = [:]
        for e in entries(on: day) {
            let amount = e.amount(settings)
            guard amount > 0 else { continue }
            let key = e.bookID?.uuidString ?? "none"
            if sums[key] == nil { order.append(key) }
            sums[key] = ((sums[key]?.0 ?? 0) + amount, e.color)
        }
        var running = 0.0
        return order.compactMap { key in
            guard let (sum, color) = sums[key] else { return nil }
            running += sum
            return FillLayer(id: key, color: color, top: min(1, running / Double(max(1, settings.dailyGoal))))
        }
    }

    private var readDays: Set<String> {
        Set(entries.filter { $0.pages > 0 || $0.seconds > 0 }.map { Self.dayKey($0.date, calendar) })
    }

    func isRestDay(_ day: Date) -> Bool {
        settings.restWeekdays.contains(calendar.component(.weekday, from: day))
            || settings.restDays.contains(Self.dayKey(day, calendar))
    }

    /// Days read in a row. Planned rest days neither count nor break it, and
    /// today only counts once you have read.
    func streak(today: Date) -> Int {
        guard let first = entries.map(\.date).min() else { return 0 }
        let read = readDays
        let start = calendar.startOfDay(for: first)
        var day = calendar.startOfDay(for: today)
        var count = 0
        if !read.contains(Self.dayKey(day, calendar)) { day = previous(day) }
        while day >= start {
            if read.contains(Self.dayKey(day, calendar)) { count += 1 }
            else if !isRestDay(day) { break }
            day = previous(day)
        }
        return count
    }

    func longestStreak(today: Date) -> Int {
        guard let first = entries.map(\.date).min() else { return 0 }
        let read = readDays
        var day = calendar.startOfDay(for: first)
        let end = calendar.startOfDay(for: today)
        var best = 0, run = 0
        while day <= end {
            if read.contains(Self.dayKey(day, calendar)) { run += 1; best = max(best, run) }
            else if !isRestDay(day) { run = 0 }
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? end.addingTimeInterval(1)
        }
        return best
    }

    func fullDays() -> Int {
        Set(entries.map { calendar.startOfDay(for: $0.date) }).filter { fraction(on: $0) >= 1 }.count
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

    private func previous(_ day: Date) -> Date {
        calendar.date(byAdding: .day, value: -1, to: day) ?? .distantPast
    }
}
