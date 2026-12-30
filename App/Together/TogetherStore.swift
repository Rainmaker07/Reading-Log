import CloudKit
import Foundation
import Observation
import SwiftData

/// Your group, what you share with it, and what the others shared.
@MainActor
@Observable
final class TogetherStore {
    struct Saved: Codable, Equatable {
        var code: String?
        var member = UUID().uuidString
        var name = ""
        var sharesPicture = true
        var sharesStreak = true
        var sharesBook = true
        var sharesChallenges = true
        var shared: Profile.Shared?
        var cheers: [String: String] = [:]
        var friends: [Profile] = []
    }

    static let shared = TogetherStore()
    private static let key = "together"

    /// False in builds made without iCloud, where touching CloudKit would crash.
    static let isAvailable = Demo.isOn || (Bundle.main.object(forInfoDictionaryKey: "TogetherEnabled") as? String) == "YES"

    private(set) var saved: Saved { didSet { if saved != oldValue { persist() } } }
    private(set) var problem: String?
    private(set) var isBusy = false
    /// A code that arrived by link and has not been joined yet.
    var pendingCode: String?

    @ObservationIgnored private let transport: TogetherTransport
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var waiting: Task<Void, Never>?

    init(transport: TogetherTransport = CloudTransport(), defaults: UserDefaults? = Demo.isOn ? nil : AppGroup.defaults) {
        self.transport = transport
        self.defaults = defaults
        saved = defaults?.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
    }

    var code: GroupCode? { saved.code.flatMap { GroupCode($0) } }
    var friends: [Profile] { saved.friends.sorted { $0.name < $1.name } }
    private var recordName: String? { code.map { "\($0.room)-\(saved.member)" } }

    /// The group's page goal for this week, from whoever set it last.
    func sharedGoal(week: String) -> Profile.Shared? {
        (friends.compactMap(\.shared) + [saved.shared].compactMap { $0 }).filter { $0.week == week }.max { $0.setAt < $1.setAt }
    }

    func change(_ change: (inout Saved) -> Void) {
        change(&saved)
        publishSoon()
    }

    func startGroup(name: String) {
        saved.name = name
        saved.code = GroupCode().text
        saved.friends = []
        publishSoon()
    }

    /// False if the text holds no code.
    func join(_ pasted: String, name: String) -> Bool {
        guard let code = GroupCode(pasted) else { return false }
        saved.name = name
        saved.code = code.text
        saved.friends = []
        pendingCode = nil
        publishSoon()
        return true
    }

    /// Takes your record away with you.
    func leave() async {
        waiting?.cancel()
        if let recordName, !Demo.isOn {
            do { try await transport.delete(name: recordName) } catch let error as CKError where error.code == .unknownItem {} catch {
                problem = "You couldn't be removed from the group. Check your connection, then try again."
                return
            }
        }
        saved.code = nil
        saved.friends = []
        saved.shared = nil
        saved.cheers = [:]
        problem = nil
    }

    func publishSoon() {
        guard code != nil, Self.isAvailable, !Demo.isOn else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { await refresh() }
        }
    }

    /// Sends what is yours, then reads what is theirs.
    func refresh(now: Date = Date()) async {
        guard let code, let recordName, Self.isAvailable, !Demo.isOn else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let mine = Self.profile(saved, context: Store.container.mainContext, settings: SettingsStore.shared.value, now: now)
            try await transport.save(code.seal(mine), name: recordName, room: code.room)
            let others = try await transport.fetch(room: code.room).compactMap { code.open($0) }.filter { $0.member != saved.member }
            guard code == self.code else { return }
            saved.friends = others
            problem = nil
        } catch let error as CKError where error.code == .notAuthenticated {
            problem = "Sign in to iCloud in Settings to read together."
        } catch {
            problem = "Couldn't reach iCloud. It will try again."
        }
    }

    /// Only what the switches allow goes in.
    static func profile(_ saved: Saved, context: ModelContext, settings: ReadingSettings, now: Date, calendar: Calendar = .current) -> Profile {
        let entries = (try? context.fetch(ReadingEntry.withBooks)) ?? []
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        let stats = Stats(entries: entries.map(\.info), settings: settings, calendar: calendar)
        var profile = Profile(member: saved.member, name: saved.name, updated: now, day: Stats.dayKey(now, calendar), cheers: saved.cheers)
        if saved.sharesPicture {
            profile.companion = settings.companion.rawValue
            profile.layers = stats.layers(on: now).map { .init(color: $0.color.rawValue, top: $0.top) }
            profile.total = stats.total(on: now)
            profile.goal = stats.goal(on: now).amount
            profile.unit = stats.goal(on: now).unit.rawValue
        }
        if saved.sharesStreak { profile.streak = stats.streak(today: now) }
        if saved.sharesBook, let book = Store.currentBook(in: context, settings: settings) {
            profile.bookTitle = book.title
            profile.bookAuthor = book.author
        }
        if saved.sharesChallenges {
            let infos = books.map { BookInfo($0, calendar: calendar) }
            profile.challenges = settings.challenges.map { ($0, $0.progress(stats, books: infos)) }
                .filter { $0.0.isOpen($0.1, today: now, calendar: calendar) }
                .map { .init(name: $0.0.name, done: $0.1.done, total: $0.1.total, color: $0.0.color.rawValue) }
        }
        let week = weekKey(now, calendar)
        profile.shared = saved.shared.flatMap { $0.week == week ? $0 : nil }
        profile.weekPages = weekPages(stats, now: now)
        return profile
    }

    /// The first day of the week that `date` is in.
    static func weekKey(_ date: Date, _ calendar: Calendar = .current) -> String {
        Stats.dayKey(calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date, calendar)
    }

    static func weekPages(_ stats: Stats, now: Date) -> Int {
        guard let week = stats.calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        var day = week.start, sum = 0
        while day < week.end {
            sum += stats.entries(on: day).reduce(0) { $0 + $1.pages }
            day = Stats.nextDay(after: day, stats.calendar)
        }
        return sum
    }

    private func persist() {
        defaults?.set(try? JSONEncoder().encode(saved), forKey: Self.key)
    }

    /// Made-up friends for screenshots.
    func fillDemo(now: Date = Date()) {
        saved.name = "You"
        saved.code = GroupCode().text
        let day = Stats.dayKey(now, .current), week = Self.weekKey(now)
        saved.friends = [Profile(member: "alex", name: "Alex", updated: now, day: day, companion: Companion.owl.rawValue,
                                 layers: [.init(color: CoverColor.blue.rawValue, top: 0.55), .init(color: CoverColor.pink.rawValue, top: 1)],
                                 total: 40, goal: 40, unit: "pages", streak: 11, bookTitle: "Dracula", bookAuthor: "Bram Stoker",
                                 shared: .init(pages: 500, week: week, setAt: now), weekPages: 164)]
    }
}
