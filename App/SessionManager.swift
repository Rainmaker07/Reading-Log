import ActivityKit
import Foundation
import SwiftUI

@MainActor
final class SessionManager: ObservableObject {
    static let shared = SessionManager()
    private static let key = "session"

    @Published private(set) var state: SessionState? { didSet { save() } }

    private init() {
        if !Demo.isOn, let data = AppGroup.defaults.data(forKey: Self.key) {
            state = try? JSONDecoder().decode(SessionState.self, from: data)
        }
    }

    func start(_ book: Book) {
        guard state == nil else { return }
        let new = SessionState(bookID: book.id, title: book.title, author: book.author,
                               colorRaw: book.colorRaw, runningSince: Date(), isAudio: book.isAudio)
        state = new
        guard !Demo.isOn, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: ReadingAttributes(),
                                  content: ActivityContent(state: new, staleDate: nil))
    }

    func toggle() {
        guard var next = state else { return }
        next.toggle(at: Date())
        state = next
        Task {
            for activity in Activity<ReadingAttributes>.activities {
                await activity.update(ActivityContent(state: next, staleDate: nil))
            }
        }
    }

    func pause() { if state?.isRunning == true { toggle() } }

    func end() {
        state = nil
        Task {
            for activity in Activity<ReadingAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func save() {
        guard !Demo.isOn else { return }
        AppGroup.defaults.set(state.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }
}

@MainActor
enum QuickLog {
    @discardableResult
    static func add(_ amount: Int) -> ReadingEntry? {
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
