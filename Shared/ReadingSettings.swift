import Foundation
import Combine

enum GoalUnit: String, CaseIterable, Codable, Identifiable {
    case pages, minutes
    var id: String { rawValue }
    var title: String { self == .pages ? "Pages" : "Minutes" }
}

/// What a day had to reach to be full.
struct DailyGoal: Codable, Equatable {
    var unit: GoalUnit
    var amount: Int
    var countListening: Bool
}

/// A goal and the first day it counted for.
struct GoalPeriod: Codable, Equatable {
    var from: String
    var goal: DailyGoal
}

struct ReadingSettings: Codable, Equatable {
    var unit: GoalUnit = .pages
    var pagesGoal = 30
    var minutesGoal = 30
    var yearGoal = 12
    var restWeekdays: Set<Int> = []
    var restDays: Set<String> = []
    var companion: Companion = .cat
    /// Which picture each past day was filled with.
    var dayCompanions: [String: String] = [:]
    var unlocked: Set<String> = []
    /// When the challenges that start from nothing began counting.
    var featsSince: Date?
    /// Books that have been given up on, by when.
    var stoppedBooks: [String: Date] = [:]
    /// Which books are logged by percentage, once chosen on the logging screen.
    var percentBooks: [String: Bool] = [:]
    var currentBookID: UUID?
    /// Whether listening fills a page goal.
    var countListening = true
    /// Every goal there has been, oldest first, so a new goal leaves earlier days as they were.
    var goalHistory: [GoalPeriod] = []
    var quickPages = [1, 5, 10]
    var quickMinutes = [5, 10, 15]
    /// Minutes after midnight, or nil for no reminder.
    var reminder: Int?
    var challenges: [Challenge] = []

    /// Audiobooks are always added to by the minute.
    func quickAmounts(audio: Bool) -> [Int] {
        Set(audio || unit == .minutes ? quickMinutes : quickPages).sorted()
    }

    var dailyGoal: Int { unit == .pages ? pagesGoal : minutesGoal }
    var goal: DailyGoal { DailyGoal(unit: unit, amount: dailyGoal, countListening: countListening) }

    /// The goal a day had at the time. Day keys sort like dates.
    func goal(on day: String) -> DailyGoal {
        guard let first = goalHistory.first else { return goal }
        return (goalHistory.last { $0.from <= day } ?? first).goal
    }

    /// Use this for every change to a goal: it counts from `today` on.
    mutating func changeGoal(from today: String, _ change: (inout ReadingSettings) -> Void) {
        let old = goal
        change(&self)
        guard goal != old else { return }
        if goalHistory.isEmpty { goalHistory = [GoalPeriod(from: "0000-01-01", goal: old)] }
        goalHistory.removeAll { $0.from >= today }
        goalHistory.append(GoalPeriod(from: today, goal: goal))
    }

    init() {}

    // Missing keys fall back to defaults, so an update never loses settings.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
        }
        unit = value(.unit, .pages)
        pagesGoal = value(.pagesGoal, 30)
        minutesGoal = value(.minutesGoal, 30)
        yearGoal = value(.yearGoal, 12)
        restWeekdays = value(.restWeekdays, [])
        restDays = value(.restDays, [])
        companion = value(.companion, .cat)
        dayCompanions = value(.dayCompanions, [:])
        unlocked = value(.unlocked, [])
        featsSince = (try? c.decodeIfPresent(Date.self, forKey: .featsSince)) ?? nil
        stoppedBooks = value(.stoppedBooks, [:])
        percentBooks = value(.percentBooks, [:])
        countListening = value(.countListening, true)
        currentBookID = (try? c.decodeIfPresent(UUID.self, forKey: .currentBookID)) ?? nil
        goalHistory = value(.goalHistory, [])
        quickPages = value(.quickPages, quickPages)
        quickMinutes = value(.quickMinutes, quickMinutes)
        reminder = (try? c.decodeIfPresent(Int.self, forKey: .reminder)) ?? nil
        challenges = value(.challenges, [])
    }

    func companion(on day: Date, calendar: Calendar = .current) -> Companion {
        dayCompanions[Stats.dayKey(day, calendar)].flatMap(Companion.init(rawValue:)) ?? companion
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()
    nonisolated static let key = "settings"

    @Published var value: ReadingSettings {
        didSet { if value != oldValue { save() } }
    }

    private init() {
        value = Self.load()
    }

    nonisolated static func load() -> ReadingSettings {
        guard !Demo.isOn, let data = AppGroup.defaults.data(forKey: key),
              let saved = try? JSONDecoder().decode(ReadingSettings.self, from: data)
        else { return ReadingSettings() }
        return saved
    }

    private func save() {
        guard !Demo.isOn, let data = try? JSONEncoder().encode(value) else { return }
        AppGroup.defaults.set(data, forKey: Self.key)
        WidgetRefresh.request()
    }
}
