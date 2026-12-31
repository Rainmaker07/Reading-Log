import Foundation
import SwiftData
import UIKit

/// Turning your log into what the group gets to see.
extension TogetherStore {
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
            profile.bookCover = book.coverData.flatMap { smallCovers[$0] }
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
        // Only reactions to things that are still shown, and only reads of buddy reads that still exist,
        // so that what is shared doesn't grow for ever.
        let people = saved.friends + [profile]
        let buddies = Set(people.flatMap { $0.buddies ?? [] }.map(\.id) + saved.buddies.map(\.id))
        var shown: Set<String> = []
        for person in people {
            for event in person.events ?? [] { shown.insert(key(person.member, event.id)) }
            for read in (person.reads ?? [:]).values { for note in read.notes { shown.insert(key(person.member, note.id)) } }
        }
        for note in saved.reads.values.flatMap(\.notes) { shown.insert(key(saved.member, note.id)) }
        profile.reactions = saved.friends.isEmpty ? saved.reactions : saved.reactions.filter { shown.contains($0.key) }
        profile.comments = saved.comments
        profile.nudges = saved.nudges
        profile.buddies = saved.buddies
        profile.reads = saved.friends.isEmpty ? saved.reads : saved.reads.filter { buddies.contains($0.key) }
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

    private nonisolated static let smallCovers = Memo<Data, Data?> { thumbnail($0) }

    /// Made once for each cover, as this is asked for often.
    nonisolated static let feedCovers = Memo<Data, Data?> { thumbnail($0, width: 120) }

    private nonisolated static func thumbnail(_ data: Data, width: CGFloat = 60) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0 else { return nil }
        let size = CGSize(width: width, height: (width * image.size.height / image.size.width).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.6) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
