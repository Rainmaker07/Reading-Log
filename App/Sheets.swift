import Combine
import SwiftUI

/// Knows whether a sheet is open, so the session screen can wait for it to
/// close. iOS drops a full screen cover that is shown while a sheet is up.
@MainActor
final class Sheets {
    static let shared = Sheets()

    fileprivate let close = PassthroughSubject<Void, Never>()
    private var open = 0
    var isOpen: Bool { open > 0 }
    private var next: (() -> Void)?

    func closeAll(then action: @escaping () -> Void) {
        guard open > 0 else { action(); return }
        next = action
        close.send()
        // Never leave a tap unanswered if a sheet does not report closing.
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            runNext()
        }
    }

    fileprivate func opened() { open += 1 }

    fileprivate func closed() {
        open = max(0, open - 1)
        if open == 0 { Task { runNext() } }
    }

    private func runNext() {
        let action = next
        next = nil
        action?()
    }
}

private struct ClosesForSession: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .onAppear { Sheets.shared.opened() }
            .onDisappear { Sheets.shared.closed() }
            .onReceive(Sheets.shared.close) { dismiss() }
    }
}

extension View {
    /// Put on the content of every sheet.
    func closesForSession() -> some View { modifier(ClosesForSession()) }
}
