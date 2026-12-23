import Foundation
import Combine
import WidgetKit

enum GoalUnit: String, CaseIterable, Codable, Identifiable {
    case pages, minutes
    var id: String { rawValue }
    var title: String { self == .pages ? "Pages" : "Minutes" }
    var quickAmounts: [Int] { self == .pages ? [1, 5, 10] : [5, 10, 15] }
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
    var currentBookID: UUID?
    /// Whether listening fills a page goal.
    var countListening = true

    /// Audiobooks are always added to by the minute.
    func quickAmounts(audio: Bool) -> [Int] { (audio ? GoalUnit.minutes : unit).quickAmounts }

    var dailyGoal: Int { unit == .pages ? pagesGoal : minutesGoal }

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
        countListening = value(.countListening, true)
        currentBookID = (try? c.decodeIfPresent(UUID.self, forKey: .currentBookID)) ?? nil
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
        WidgetCenter.shared.reloadAllTimelines()
    }
}
