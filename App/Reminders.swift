import SwiftData
import UserNotifications

/// A gentle daily nudge that stays quiet once you have read, and on rest days.
@MainActor
enum Reminders {
    nonisolated private static let daysAhead = 14
    private static let sessionID = "session"
    private static var center: UNUserNotificationCenter { .current() }

    /// The next moments to remind at. A day's goal need not be met, only started.
    nonisolated static func times(after now: Date, at minute: Int, hasReadToday: Bool, settings: ReadingSettings, calendar: Calendar) -> [Date] {
        let stats = Stats(entries: [], settings: settings, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        return (0..<daysAhead).compactMap { ahead in
            guard let day = calendar.date(byAdding: .day, value: ahead, to: today),
                  let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day),
                  time > now, !(ahead == 0 && hasReadToday), !stats.isRestDay(day) else { return nil }
            return time
        }
    }

    /// Asks for permission the first time. False when notifications are off for the app.
    static func allow() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Plans the next two weeks again. Call after anything that could change them.
    static func update() {
        guard !Demo.isOn else { return }
        let old = (0..<daysAhead).map { "daily\($0)" }
        let settings = SettingsStore.shared.value
        guard let minute = settings.reminder else {
            center.removePendingNotificationRequests(withIdentifiers: old)
            return
        }
        let context = Store.container.mainContext
        let day = Stats.dayKey(Date(), .current)
        let read = (try? context.fetchCount(FetchDescriptor<ReadingEntry>(
            predicate: #Predicate<ReadingEntry> { $0.dayKey == day && ($0.pages > 0 || $0.seconds > 0) }))) ?? 0
        let content = UNMutableNotificationContent()
        content.title = "Time for a few pages?"
        content.body = Store.currentBook(in: context, settings: settings).map { "\($0.title) is waiting where you left it." } ?? "A few minutes is enough."
        content.sound = .default
        let times = times(after: Date(), at: minute, hasReadToday: read > 0, settings: settings, calendar: .current)
        center.removePendingNotificationRequests(withIdentifiers: old)
        for (i, time) in times.enumerated() { add("daily\(i)", content, at: time) }
    }

    /// A timer that runs for hours was probably forgotten. Says nothing unless notifications are allowed.
    static func askLater(about session: SessionState?) {
        guard !Demo.isOn else { return }
        center.removePendingNotificationRequests(withIdentifiers: [sessionID])
        guard let session, let since = session.runningSince else { return }
        let content = UNMutableNotificationContent()
        content.title = "Still reading?"
        content.body = "The timer for \(session.title) has been running for a while."
        add(sessionID, content, at: max(since, session.confirmedAt ?? since).addingTimeInterval(SessionState.longTime))
    }

    private static func add(_ id: String, _ content: UNNotificationContent, at time: Date) {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: time)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }
}
