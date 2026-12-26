import Foundation
import ActivityKit

/// A reading session that survives the app being closed.
struct SessionState: Codable, Hashable {
    var bookID: UUID
    var title: String
    var author: String
    var colorRaw: Int
    var accumulated: TimeInterval = 0
    var runningSince: Date?
    /// Optional so a session saved by an older version still loads.
    var isAudio: Bool?
    /// Time from before the last pause for each day, so reading past midnight counts for both.
    var byDay: [String: TimeInterval]?
    /// The last time you said that you were still reading.
    var confirmedAt: Date?

    var symbol: String { isAudio == true ? "headphones" : "book.fill" }
    var isRunning: Bool { runningSince != nil }

    func elapsed(at now: Date) -> TimeInterval {
        accumulated + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }
    /// The moment a count-up clock should appear to have started.
    var clockStart: Date? { runningSince?.addingTimeInterval(-accumulated) }

    mutating func toggle(at now: Date) {
        if isRunning {
            byDay = secondsByDay(at: now)
            accumulated = elapsed(at: now)
            runningSince = nil
        } else {
            runningSince = now
        }
    }

    /// A timer that has run this long was probably forgotten.
    static let longTime: TimeInterval = 3 * 3600

    func isForgotten(at now: Date) -> Bool {
        guard let runningSince else { return false }
        return now.timeIntervalSince(max(runningSince, confirmedAt ?? runningSince)) >= Self.longTime
    }

    private func secondsByDay(at now: Date, _ calendar: Calendar = .current) -> [String: TimeInterval] {
        var sums = byDay ?? [:]
        // Time saved by an older version has no day of its own.
        if byDay == nil, accumulated > 0 { sums[Stats.dayKey(runningSince ?? now, calendar)] = accumulated }
        guard var start = runningSince else { return sums }
        while start < now {
            let end = min(now, Stats.nextDay(after: start, calendar))
            sums[Stats.dayKey(start, calendar), default: 0] += end.timeIntervalSince(start)
            start = end
        }
        return sums
    }

    /// The session as something to log: one part a day, each with a moment on that day.
    /// Less than a minute on either side of midnight joins its neighbour.
    func parts(at now: Date, calendar: Calendar = .current) -> [SessionPart] {
        let days = secondsByDay(at: now, calendar).sorted { $0.key < $1.key }
        let today = Stats.dayKey(now, calendar)
        let shares = Stats.split(Int(elapsed(at: now)), by: days.map { Int($0.value) })
        var parts: [SessionPart] = []
        var spare = 0
        for (day, seconds) in zip(days, shares) {
            if seconds < 60, day.key != days.last?.key { spare += seconds; continue }
            if seconds < 60, !parts.isEmpty { parts[parts.count - 1].seconds += seconds + spare; spare = 0; continue }
            let end = Stats.day(day.key, calendar).map { Stats.nextDay(after: $0, calendar).addingTimeInterval(-1) }
            parts.append(SessionPart(date: day.key == today ? now : end ?? now, seconds: seconds + spare))
            spare = 0
        }
        return parts
    }
}

struct SessionPart: Equatable {
    var date: Date
    var seconds: Int
}

struct ReadingAttributes: ActivityAttributes {
    typealias ContentState = SessionState
}

extension TimeInterval {
    var clock: String {
        let s = Int(self)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                         : String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension Int {
    /// "1 page", "2 pages".
    func of(_ noun: String) -> String { "\(self) \(noun)\(self == 1 ? "" : "s")" }

    /// Seconds as "3h 25m".
    var hoursMinutes: String {
        self >= 3600 ? "\(self / 3600)h \(self / 60 % 60)m" : "\(self / 60)m"
    }
}
