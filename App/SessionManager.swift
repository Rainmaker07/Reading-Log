import ActivityKit
import Foundation
import SwiftUI

@MainActor
final class SessionManager: ObservableObject {
    static let shared = SessionManager(defaults: Demo.isOn ? nil : AppGroup.defaults)
    private static let key = "session"

    @Published private(set) var state: SessionState? { didSet { save() } }

    /// Where a session is kept while the app is closed.
    private let defaults: UserDefaults?

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        if let data = defaults?.data(forKey: Self.key) {
            state = try? JSONDecoder().decode(SessionState.self, from: data)
        }
        if state == nil { endActivities() }
    }

    func start(_ book: Book) {
        guard state == nil else { return }
        let new = SessionState(bookID: book.id, title: book.title, author: book.author,
                               colorRaw: book.colorRaw, runningSince: Date(), isAudio: book.isAudio)
        state = new
        Reminders.askLater(about: new)
        endActivities()
        guard !Demo.isOn, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: ReadingAttributes(),
                                  content: ActivityContent(state: new, staleDate: nil))
    }

    func toggle() {
        state?.toggle(at: Date())
        Reminders.askLater(about: state)
        Task { await updateActivities() }
    }

    func toggleAndWait() async {
        state?.toggle(at: Date())
        Reminders.askLater(about: state)
        await updateActivities()
    }

    private func updateActivities() async {
        for activity in Activity<ReadingAttributes>.activities {
            // Read the state each time, so quick taps always end on the latest one.
            guard let state else { return }
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
    }

    func pause() { if state?.isRunning == true { toggle() } }

    func end() {
        state = nil
        Reminders.askLater(about: nil)
        endActivities()
    }

    /// Ends the session in the same step as logging it, so closing the app
    /// right after saving can't bring it back to be logged twice. If it
    /// can't be saved, the session stays.
    func finish(_ log: @MainActor () -> ReadingEntry?) -> ReadingEntry? {
        guard let entry = log() else { return nil }
        end()
        return entry
    }

    /// Someone who is still reading is not asked again for a while.
    func confirm() {
        state?.confirmedAt = Date()
        Reminders.askLater(about: state)
    }

    private func endActivities() {
        let old = Activity<ReadingAttributes>.activities
        guard !old.isEmpty else { return }
        Task { for activity in old { await activity.end(nil, dismissalPolicy: .immediate) } }
    }

    private func save() {
        defaults?.set(state.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }
}

@MainActor
enum QuickLog {
    /// Does nothing if a timer is already running, or there is no such book.
    static func startSession(audio: Bool) {
        let settings = SettingsStore.shared
        guard let book = Store.currentBook(in: Store.container.mainContext, settings: settings.value,
                                           format: audio ? .audio : .print) else { return }
        SessionManager.shared.start(book)
    }

    @discardableResult
    static func add(_ amount: Int) -> ReadingEntry? {
        // Shortcuts can pass any number.
        guard (1...1440).contains(amount) else { return nil }
        let settings = SettingsStore.shared
        let context = Store.container.mainContext
        let book = Store.currentBook(in: context, settings: settings.value)
        if let book, book.isAudio {
            let seconds = amount * 60
            return ReadingActions.log(in: context, settings: settings, book: book, pages: 0, seconds: seconds,
                                      audioAdvance: Int((Double(seconds) * book.speed).rounded()))
        }
        let pages = settings.value.unit == .pages
        // Pages need a book to belong to; minutes can stand alone.
        if pages && book == nil { return nil }
        return ReadingActions.log(in: context, settings: settings, book: book,
                                  pages: pages ? amount : 0, seconds: pages ? 0 : amount * 60)
    }
}
