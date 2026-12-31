import Foundation
import Observation
import SwiftData
import UIKit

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
        var sharesFinished = true
        var shared: Profile.Shared?
        var cheers: [String: String] = [:]
        var friends: [Profile] = []
        /// Empty means the same picture as on Today.
        var picture = ""
        var color = 0
        var reactions: [String: String] = [:]
        var comments: [Profile.Comment] = []
        var nudges: [String: Date] = [:]
        var recommendations: [Profile.Event] = []
        var buddies: [Profile.Buddy] = []
        var reads: [String: Profile.Read] = [:]
        /// Events the group has been notified of.
        var told: Set<String> = []
        /// Weeks in which the group reached its page goal.
        var goalWeeks: Set<String> = []
        /// The day each cheer or nudge from a friend was last played.
        var played: [String: String] = [:]

        init() {}

        /// What an older version saved lacks the newer parts, and must not be lost for that.
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) throws {
                if let found = try box.decodeIfPresent(T.self, forKey: key) { value = found }
            }
            code = try box.decodeIfPresent(String.self, forKey: .code)
            shared = try box.decodeIfPresent(Profile.Shared.self, forKey: .shared)
            try read(.member, &member); try read(.name, &name); try read(.sharesPicture, &sharesPicture)
            try read(.sharesStreak, &sharesStreak); try read(.sharesBook, &sharesBook)
            try read(.sharesChallenges, &sharesChallenges); try read(.sharesFinished, &sharesFinished)
            try read(.cheers, &cheers); try read(.friends, &friends); try read(.picture, &picture); try read(.color, &color)
            try read(.reactions, &reactions); try read(.comments, &comments); try read(.nudges, &nudges)
            try read(.recommendations, &recommendations); try read(.buddies, &buddies); try read(.reads, &reads)
            try read(.told, &told); try read(.goalWeeks, &goalWeeks); try read(.played, &played)
        }
    }

    static let shared = TogetherStore()
    private static let key = "together"

    /// False in builds made without a server to share through.
    static let isAvailable = Demo.isOn || (!TogetherSetup.project.isEmpty && !TogetherSetup.apiKey.isEmpty)

    private(set) var saved: Saved { didSet { if saved != oldValue { persist() } } }
    private(set) var problem: String?
    private(set) var isBusy = false
    /// A code that arrived by link and has not been joined yet.
    var pendingCode: String?
    /// A notification was tapped, so Together should be shown.
    var openRequested = false
    /// This iPhone's address for notifications.
    @ObservationIgnored var push: String? { didSet { if push != oldValue { publishSoon() } } }

    @ObservationIgnored private let transport: TogetherTransport
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var waiting: Task<Void, Never>?

    init(transport: TogetherTransport = FirebaseTransport(), defaults: UserDefaults? = Demo.isOn ? nil : AppGroup.defaults) {
        self.transport = transport
        self.defaults = defaults
        saved = defaults?.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
    }

    var code: GroupCode? { saved.code.flatMap { GroupCode($0) } }
    var friends: [Profile] { saved.friends.sorted { $0.name < $1.name } }

    /// The group's page goal for this week, from whoever set it last.
    func sharedGoal(week: String) -> Profile.Shared? {
        (friends.compactMap(\.shared) + [saved.shared].compactMap { $0 }).filter { $0.week == week }.max { $0.setAt < $1.setAt }
    }

    func change(_ change: (inout Saved) -> Void) {
        change(&saved)
        publishSoon()
    }

    // MARK: Joining and leaving

    func startGroup(name: String) { enter(GroupCode(), name: name) }

    /// False if the text holds no code.
    func join(_ pasted: String, name: String) -> Bool {
        guard let code = GroupCode(pasted) else { return false }
        enter(code, name: name)
        pendingCode = nil
        return true
    }

    private func enter(_ code: GroupCode, name: String) {
        saved.name = name
        saved.code = code.text
        saved.friends = []
        Push.register()
        publishSoon()
    }

    /// Takes your record away with you.
    func leave() async {
        waiting?.cancel()
        if let code, !Demo.isOn {
            do { try await transport.delete(member: saved.member, room: code.room) } catch {
                problem = "You couldn't be removed from the group. Check your connection, then try again."
                return
            }
        }
        var fresh = Saved()
        fresh.name = saved.name
        fresh.member = saved.member
        fresh.picture = saved.picture
        fresh.color = saved.color
        saved = fresh
        problem = nil
    }

    // MARK: Telling and asking

    func publishSoon() {
        guard code != nil, Self.isAvailable, !Demo.isOn else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(2))
            // On its own, so that the next change only cancels the wait, not what is being sent.
            if !Task.isCancelled { Task { await refresh() } }
        }
    }

    /// Sends what is yours, then reads what is theirs.
    func refresh(now: Date = Date()) async {
        guard let code, Self.isAvailable, !Demo.isOn, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let member = try await transport.member()
            if saved.member != member { saved.member = member }
            updateReads()
            let mine = mine(now: now)
            try await transport.save(code.seal(mine), member: member, room: code.room, push: push)
            let others: [Profile] = try await transport.fetch(room: code.room).compactMap { entry in
                guard entry.member != member, var profile = code.open(entry.data) else { return nil }
                // Who wrote it is what the server says, not what the text says.
                profile.member = entry.member
                return profile
            }
            guard code == self.code else { return }
            saved.friends = others
            problem = nil
            unlockAnimals(mine, now: now)
            await tell(mine, now: now)
        } catch is CancellationError {
            // Left the screen before it was done. Nothing is wrong.
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            // The number tells a refused request from a connection that dropped.
            let number = if case TogetherError.server(let status) = error { status } else { (error as NSError).code }
            problem = "Couldn't reach your group. It will try again. (\(number))"
        }
    }

    /// Animals that reading together has earned stay earned.
    private func unlockAnimals(_ mine: Profile, now: Date) {
        guard !saved.friends.isEmpty else { return }
        let week = Self.weekKey(now)
        if let goal = sharedGoal(week: week) {
            let theirs = saved.friends.filter { Self.weekKey($0.updated) == week }.reduce(0) { $0 + ($1.weekPages ?? 0) }
            if (mine.weekPages ?? 0) + theirs >= goal.pages { saved.goalWeeks.insert(week) }
        }
        let calendar = Calendar.current
        let entries = (try? Store.container.mainContext.fetch(ReadingEntry.withBooks)) ?? []
        let books = (try? Store.container.mainContext.fetch(FetchDescriptor<Book>())) ?? []
        let myDays = Array(Set(entries.map { Stats.dayKey($0.date, calendar) }))
        let finished = Self.events(books, streak: 0, now: now, calendar).filter { $0.kind == .finished }.map(\.title)
        let earned = Milestones.earned(me: saved.member, friends: saved.friends, reactions: saved.reactions, buddies: buddies,
                                       reads: saved.reads, myDays: myDays, finished: finished, goalWeeks: saved.goalWeeks.count, today: now)
        let new = Set(earned.map(\.rawValue)).subtracting(SettingsStore.shared.value.unlocked)
        if !new.isEmpty { SettingsStore.shared.value.unlocked.formUnion(new) }
    }

    /// Notifies the others once of a book that was just finished or started.
    private func tell(_ mine: Profile, now: Date) async {
        guard let code else { return }
        for event in mine.events ?? [] where !saved.told.contains(event.id) && now.timeIntervalSince(event.date) < 36 * 3600 {
            saved.told.insert(event.id)
            if event.kind == .finished || event.kind == .started {
                await transport.notify(room: code.room, kind: event.kind.rawValue, to: nil, name: saved.name)
            }
        }
    }

    private func send(_ kind: String, to: String? = nil) {
        guard let code, !Demo.isOn else { return }
        Task {
            await refresh()
            await transport.notify(room: code.room, kind: kind, to: to, name: saved.name)
        }
    }

    // MARK: Reacting

    nonisolated static func key(_ member: String, _ event: String) -> String { "\(member)/\(event)" }

    func react(_ emoji: String, to event: String, of member: String) {
        let key = Self.key(member, event)
        if saved.reactions[key] == emoji {
            change { $0.reactions[key] = nil }
        } else {
            change { $0.reactions[key] = emoji }
            if member != saved.member { send("reaction", to: member) }
        }
    }

    func comment(_ text: String, on key: String, of member: String) {
        let text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
        guard !text.isEmpty else { return }
        change { $0.comments = Array(($0.comments + [.init(on: key, text: text, date: Date())]).suffix(60)) }
        if member != saved.member { send("reaction", to: member) }
    }

    /// Once a day for each person.
    func nudge(_ member: String) {
        guard !isNudged(member) else { return }
        change { $0.nudges[member] = Date() }
        send("nudge", to: member)
    }

    func isNudged(_ member: String) -> Bool { saved.nudges[member].map(Calendar.current.isDateInToday) == true }

    func cheer(_ member: String, day: String) {
        change { $0.cheers[member] = day }
        send("reaction", to: member)
    }

    /// A cheer or nudge a friend sent you today that has not been played yet.
    func arrival(day: String) -> (friend: Profile, isNudge: Bool)? {
        for friend in friends {
            if friend.cheers[saved.member] == day, saved.played["cheer/\(friend.member)"] != day { return (friend, false) }
            if friend.nudges?[saved.member].map(Calendar.current.isDateInToday) == true,
               saved.played["nudge/\(friend.member)"] != day { return (friend, true) }
        }
        return nil
    }

    func markPlayed(_ member: String, isNudge: Bool, day: String) {
        saved.played["\(isNudge ? "nudge" : "cheer")/\(member)"] = day
    }

    func recommend(_ book: Book, to member: String) {
        let event = Profile.Event(id: "r-" + UUID().uuidString, kind: .recommends, date: Date(),
                                  title: book.title, author: book.author, color: book.colorRaw, to: member)
        change { $0.recommendations = Array(($0.recommendations + [event]).suffix(10)) }
        send("reaction", to: member)
    }

    // MARK: Buddy reads

    nonisolated static let checkpoints = [25, 50, 75, 100]

    /// Every buddy read anyone in the group has started, newest first.
    var buddies: [Profile.Buddy] {
        var seen: Set<String> = []
        return (saved.buddies + friends.flatMap { $0.buddies ?? [] })
            .filter { seen.insert($0.id).inserted }.sorted { $0.started > $1.started }
    }

    var currentBuddy: Profile.Buddy? { buddies.first { saved.reads[$0.id] != nil } }
    var invitation: Profile.Buddy? { buddies.first { saved.reads[$0.id] == nil && Date().timeIntervalSince($0.started) < 60 * 86_400 } }

    func startBuddy(_ book: Book, weeks: Int, strict: Bool) {
        let buddy = Profile.Buddy(title: book.title, author: book.author, pages: book.totalPages, color: book.colorRaw,
                                  started: Date(), weeks: weeks, strict: strict, cover: book.coverData.flatMap { Self.feedCovers[$0] }, audio: book.isAudio)
        change {
            $0.buddies = Array(($0.buddies + [buddy]).suffix(10))
            $0.reads[buddy.id] = .init()
        }
        updateReads()
        send("buddy")
    }

    /// Adds the book to your library if it isn't there.
    func join(_ buddy: Profile.Buddy) {
        let context = Store.container.mainContext
        if book(for: buddy) == nil {
            let book = Book(title: buddy.title, author: buddy.author, totalPages: buddy.pages,
                            color: CoverColor(rawValue: buddy.color) ?? .tomato)
            book.needsDetails = true
            context.insert(book)
            guard ReadingActions.save(context) else { return }
            BookDetails.fill(in: context)
        }
        change { $0.reads[buddy.id] = .init() }
        updateReads()
    }

    func book(for buddy: Profile.Buddy) -> Book? {
        var wanted = BookImport.Shelf()
        wanted.add(buddy.title, buddy.author, isbn: nil)
        return ((try? Store.container.mainContext.fetch(FetchDescriptor<Book>())) ?? []).first {
            var shelf = wanted
            return !shelf.add($0.title, $0.author, isbn: nil)
        }
    }

    /// How far you are comes from your own log.
    private func updateReads() {
        for buddy in buddies where saved.reads[buddy.id] != nil {
            guard let book = book(for: buddy) else { continue }
            saved.reads[buddy.id]?.percent = book.status == .finished ? 1 : book.progress
            saved.reads[buddy.id]?.rating = book.rating
        }
    }

    func addNote(_ text: String, quote: String, to buddy: Profile.Buddy) {
        updateReads()
        let note = Profile.Note(at: saved.reads[buddy.id]?.percent ?? 0, text: String(text.prefix(500)),
                                quote: String(quote.prefix(300)), date: Date())
        change { $0.reads[buddy.id]?.notes.append(note) }
        send("note")
    }

    // MARK: What is shared

    private func mine(now: Date) -> Profile {
        Self.profile(saved, context: Store.container.mainContext, settings: SettingsStore.shared.value, now: now,
                     session: SessionManager.shared.state)
    }

    var myProfile: Profile { mine(now: Date()) }

    /// Only what the switches allow goes in.
    static func profile(_ saved: Saved, context: ModelContext, settings: ReadingSettings, now: Date, calendar: Calendar = .current,
                        session: SessionState? = nil) -> Profile {
        let entries = (try? context.fetch(ReadingEntry.withBooks)) ?? []
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        let stats = Stats(entries: entries.map(\.info), settings: settings, calendar: calendar)
        var profile = Profile(member: saved.member, name: saved.name, updated: now, day: Stats.dayKey(now, calendar), cheers: saved.cheers)
        profile.color = saved.color
        if saved.sharesPicture {
            profile.companion = saved.picture.isEmpty ? settings.companion.rawValue : saved.picture
            profile.layers = stats.layers(on: now).map { .init(color: $0.color.rawValue, top: $0.top) }
            profile.total = stats.total(on: now)
            profile.goal = stats.goal(on: now).amount
            profile.unit = stats.goal(on: now).unit.rawValue
        }
        if saved.sharesStreak {
            profile.streak = stats.streak(today: now)
            profile.days = (0..<60).compactMap { calendar.date(byAdding: .day, value: -$0, to: now) }
                .filter { !stats.entries(on: $0).isEmpty }.map { Stats.dayKey($0, calendar) }
        }
        if saved.sharesBook, let book = Store.currentBook(in: context, settings: settings) {
            profile.bookTitle = book.title
            profile.bookAuthor = book.author
            profile.bookAudio = book.isAudio
            profile.bookPercent = book.progress
            profile.bookCover = book.coverData.flatMap { thumbnail($0) }
            if let session, session.isRunning { profile.timerStart = session.clockStart }
        }
        if saved.sharesChallenges {
            let infos = books.map { BookInfo($0, calendar: calendar) }
            var goals: [Profile.Goal] = []
            for challenge in settings.challenges {
                let progress = challenge.progress(stats, books: infos)
                if challenge.isOpen(progress, today: now, calendar: calendar) {
                    goals.append(.init(name: challenge.name, done: progress.done, total: progress.total, color: challenge.color.rawValue))
                }
            }
            profile.challenges = goals
        }
        if saved.sharesFinished {
            let news = events(books, streak: saved.sharesStreak ? stats.streak(today: now) : 0, now: now, calendar) + saved.recommendations
            profile.events = withBookDetails(news, books)
        }
        let week = weekKey(now, calendar)
        profile.shared = saved.shared.flatMap { $0.week == week ? $0 : nil }
        profile.weekPages = weekPages(stats, now: now)
        profile.monthPages = entries.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }.reduce(0) { $0 + $1.pages }
        profile.reactions = saved.reactions
        profile.comments = saved.comments
        profile.nudges = saved.nudges
        profile.buddies = saved.buddies
        profile.reads = saved.reads
        return profile
    }

    /// Books finished or started lately. Reads from before a book was added are history, not news.
    nonisolated static func events(_ books: [Book], streak: Int, now: Date, _ calendar: Calendar) -> [Profile.Event] {
        var events: [Profile.Event] = []
        for book in books {
            if book.status == .finished, let done = book.finishedAt, now.timeIntervalSince(done) < 60 * 86_400,
               done >= calendar.startOfDay(for: book.addedAt) {
                events.append(.init(id: "f-\(book.id.uuidString)-\(Stats.dayKey(done, calendar))", kind: .finished, date: done,
                                    title: book.title, author: book.author, color: book.colorRaw,
                                    rating: book.rating > 0 ? book.rating : nil))
            }
            if book.status == .reading, !book.needsDetails, now.timeIntervalSince(book.addedAt) < 30 * 86_400 {
                events.append(.init(id: "s-\(book.id.uuidString)", kind: .started, date: book.addedAt,
                                    title: book.title, author: book.author, color: book.colorRaw))
            }
        }
        if [7, 14, 30, 50, 100, 200, 365].contains(streak) {
            events.append(.init(id: "k-\(streak)-\(Stats.dayKey(now, calendar))", kind: .streak, date: calendar.startOfDay(for: now), days: streak))
        }
        return Array(events.sorted { $0.date > $1.date }.prefix(30))
    }

    /// News says whether the book is listened to. The newest also carries its cover,
    /// so that the others see it too. Only the newest, as everything shared has to stay small.
    private static func withBookDetails(_ news: [Profile.Event], _ books: [Book]) -> [Profile.Event] {
        let newest = Set(news.sorted { $0.date > $1.date }.prefix(12).map(\.id))
        return news.map { event in
            let same = books.filter { $0.title == event.title && $0.author == event.author }
            guard let book = same.first(where: { $0.coverData != nil }) ?? same.first else { return event }
            var event = event
            event.audio = book.isAudio
            if newest.contains(event.id), let data = book.coverData { event.cover = feedCovers[data] }
            return event
        }
    }

    /// Made once for each cover, as this is asked for often.
    private nonisolated static let feedCovers = Memo<Data, Data?> { thumbnail($0, width: 120) }

    private nonisolated static func thumbnail(_ data: Data, width: CGFloat = 60) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0 else { return nil }
        let size = CGSize(width: width, height: (width * image.size.height / image.size.width).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.6) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Days in a row that you and someone else both read.
    nonisolated static func pairStreak(_ mine: [String], _ theirs: [String], today: Date, calendar: Calendar = .current) -> Int {
        let both = Set(mine).intersection(theirs)
        var day = today, count = 0
        // Today may still happen.
        if !both.contains(Stats.dayKey(day, calendar)) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        while both.contains(Stats.dayKey(day, calendar)), let before = calendar.date(byAdding: .day, value: -1, to: day) {
            count += 1
            day = before
        }
        return count
    }

    /// The first day of the week that `date` is in.
    nonisolated static func weekKey(_ date: Date, _ calendar: Calendar = .current) -> String {
        Stats.dayKey(calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date, calendar)
    }

    nonisolated static func weekPages(_ stats: Stats, now: Date) -> Int {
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
        let buddy = Profile.Buddy(id: "demo", title: "The Moonstone", author: "Wilkie Collins", pages: 528, color: CoverColor.teal.rawValue,
                                  started: now.addingTimeInterval(-7 * 86_400), weeks: 4, strict: true)
        saved.reads["demo"] = .init(percent: 0.46, notes: [.init(at: 0.31, text: "I trust nobody in this house.", date: now)])
        saved.friends = [Profile(member: "alex", name: "Alex", updated: now, day: day, companion: Companion.owl.rawValue,
                                 layers: [.init(color: CoverColor.blue.rawValue, top: 0.55), .init(color: CoverColor.pink.rawValue, top: 1)],
                                 total: 40, goal: 40, unit: "pages", streak: 11, bookTitle: "Dracula", bookAuthor: "Bram Stoker",
                                 shared: .init(pages: 500, week: week, setAt: now), weekPages: 164, color: CoverColor.blue.rawValue,
                                 bookPercent: 0.51,
                                 events: [.init(id: "f-1", kind: .finished, date: now.addingTimeInterval(-1200), title: "Emma",
                                                author: "Jane Austen", color: CoverColor.pink.rawValue, rating: 4.5)],
                                 buddies: [buddy],
                                 reads: ["demo": .init(percent: 0.6, notes: [.init(at: 0.22, text: "Sergeant Cuff and his roses!", date: now),
                                                                              .init(at: 0.55, text: "Oh no.", date: now)])],
                                 days: [day], monthPages: 320)]
    }
}
