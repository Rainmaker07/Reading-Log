import Foundation
import Observation

/// Finds books as you type, and keeps what it found until the text changes.
@MainActor
@Observable
final class BookSearch {
    enum Phase { case idle, loading, done, failed }

    private(set) var results: [FoundBook] = []
    private(set) var audiobooks: [FoundBook] = []
    private(set) var phase = Phase.idle
    private var searched = ""
    @ObservationIgnored private let pause: Duration
    @ObservationIgnored private let find: @MainActor (String) async throws -> [FoundBook]
    @ObservationIgnored private let listen: (@MainActor (String) async throws -> [FoundBook])?

    init(pause: Duration = .milliseconds(400),
         find: @escaping @MainActor (String) async throws -> [FoundBook] = { try await Catalogue.search($0) },
         listen: (@MainActor (String) async throws -> [FoundBook])? = nil) {
        self.pause = pause
        self.listen = listen
        self.find = find
    }

    func run(_ text: String) async {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard query.count >= 3 else { results = []; audiobooks = []; phase = .idle; return }
        // Coming back to the tab asks again, so keep what is already here.
        guard query != searched || phase != .done else { return }
        try? await Task.sleep(for: pause)
        guard !Task.isCancelled else { return }
        phase = .loading
        audiobooks = []
        let isbn = OpenLibrary.isbn(query)
        let listen = listen
        // An ISBN means nothing to Audible, so it waits for the title it belongs to.
        async let heard: [FoundBook] = isbn == nil ? Self.quietly(listen, query) : []
        var found: [FoundBook] = []
        var failed = false
        do { found = try await find(isbn.map { "isbn:" + $0 } ?? query) } catch { failed = true }
        var listened = await heard
        if isbn != nil, let first = found.first { listened = await Self.quietly(listen, "\(first.title) \(first.author)") }
        guard !Task.isCancelled else { return }
        results = found
        audiobooks = listened
        if !failed { searched = query }
        phase = failed && listened.isEmpty ? .failed : .done
    }

    /// Asks again for the same words, after the language changed.
    func again(_ text: String) async {
        searched = ""
        await run(text)
    }

    private static func quietly(_ search: (@MainActor (String) async throws -> [FoundBook])?, _ text: String) async -> [FoundBook] {
        guard let search else { return [] }
        return (try? await search(text)) ?? []
    }
}
