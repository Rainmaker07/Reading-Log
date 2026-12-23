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

    var symbol: String { isAudio == true ? "headphones" : "book.fill" }
    var isRunning: Bool { runningSince != nil }

    func elapsed(at now: Date) -> TimeInterval {
        accumulated + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }
    /// The moment a count-up clock should appear to have started.
    var clockStart: Date? { runningSince?.addingTimeInterval(-accumulated) }

    mutating func toggle(at now: Date) {
        if isRunning {
            accumulated = elapsed(at: now)
            runningSince = nil
        } else {
            runningSince = now
        }
    }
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
