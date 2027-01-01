import Foundation

/// How far along you are with the pictures earned by how you read.
enum Feats {
    struct Reading {
        var date: Date
        var addedAt: Date
        var seconds: Int
        var isAudio: Bool
        var isQuote: Bool
        /// False for a note or quote on its own.
        var isReading: Bool
        var bookID: UUID?
    }

    struct Title {
        var id: UUID
        var genre: Genre?
        /// Every time it was finished, oldest first.
        var finishes: [Date]
    }

    /// - Parameters:
    ///   - since: late nights, early mornings and December days count from here.
    ///   - stopped: when each book that was given up on was first seen that way.
    static func done(_ readings: [Reading], _ titles: [Title], since: Date, stopped: [String: Date],
                     calendar: Calendar = .current) -> [Companion: Int] {
        func day(_ date: Date) -> String { Stats.dayKey(date, calendar) }
        func hour(_ date: Date) -> Int { calendar.component(.hour, from: date) }
        let new = readings.filter { $0.isReading && $0.addedAt >= since }

        // The small hours belong to the night before.
        let nights = Set(new.filter { hour($0.date) >= 22 || hour($0.date) < 4 }.map { day($0.date.addingTimeInterval(-4 * 3600)) })
        let mornings = Set(new.filter { (4..<8).contains(hour($0.date)) }.map { day($0.date) })
        let decembers = Dictionary(grouping: new.filter { calendar.component(.month, from: $0.date) == 12 }) {
            calendar.component(.year, from: $0.date)
        }

        let byBook = Dictionary(grouping: readings.filter(\.isReading)) { $0.bookID }
        let isSlow = titles.contains { title in
            var previous = Date.distantPast
            for finish in title.finishes {
                let first = (byBook[title.id] ?? []).map(\.date).filter { $0 > previous && $0 <= finish }.min()
                if let first, calendar.dateComponents([.day], from: first, to: finish).day ?? 0 >= 60 { return true }
                previous = finish
            }
            return false
        }
        let cameBack = titles.contains { title in
            guard let gaveUp = stopped[title.id.uuidString] else { return false }
            return title.finishes.contains { $0 >= calendar.startOfDay(for: gaveUp) }
        }
        func finished(_ genre: Genre) -> Int { titles.filter { $0.genre == genre && !$0.finishes.isEmpty }.count }

        return [
            .bat: nights.count,
            .rooster: mornings.count,
            .whale: readings.filter(\.isAudio).reduce(0) { $0 + $1.seconds } / 3600,
            .tortoise: isSlow ? 1 : 0,
            .kangaroo: cameBack ? 1 : 0,
            .raven: finished(.mystery),
            .unicorn: finished(.fantasy),
            .octopus: finished(.scifi),
            .squirrel: readings.filter(\.isQuote).count,
            .polarBear: decembers.values.map { Set($0.map { day($0.date) }).count }.max() ?? 0,
        ]
    }

    static func earned(_ done: [Companion: Int]) -> Set<Companion> {
        Set(done.compactMap { companion, count in
            if case .feat(_, let goal, _) = companion.unlock, count >= goal { companion } else { nil }
        })
    }
}

extension ReadingSettings {
    /// Remembers what can't be worked out from the log later on.
    mutating func noteForFeats(stopped: [UUID], now: Date = Date()) {
        if featsSince == nil { featsSince = now }
        for id in stopped where stoppedBooks[id.uuidString] == nil { stoppedBooks[id.uuidString] = now }
    }
}
