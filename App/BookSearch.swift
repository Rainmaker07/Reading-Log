import Foundation
import Observation

/// Finds books as you type, and keeps what it found until the text changes.
@MainActor
@Observable
final class BookSearch {
    enum Phase { case idle, loading, done, failed }

    private(set) var results: [FoundBook] = []
    private(set) var phase = Phase.idle
    private var searched = ""
    @ObservationIgnored private let pause: Duration
    @ObservationIgnored private let find: @MainActor (String) async throws -> [FoundBook]

    init(pause: Duration = .milliseconds(400), find: @escaping @MainActor (String) async throws -> [FoundBook] = { try await OpenLibrary.search($0) }) {
        self.pause = pause
        self.find = find
    }

    func run(_ text: String) async {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard query.count >= 3 else { results = []; phase = .idle; return }
        // Coming back to the tab asks again, so keep what is already here.
        guard query != searched || phase != .done else { return }
        try? await Task.sleep(for: pause)
        guard !Task.isCancelled else { return }
        phase = .loading
        do {
            let found = try await find(OpenLibrary.isbn(query).map { "isbn:" + $0 } ?? query)
            guard !Task.isCancelled else { return }
            results = found
            searched = query
            phase = .done
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            phase = .failed
        }
    }
}
