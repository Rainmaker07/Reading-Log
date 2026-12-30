import SwiftUI
import SwiftData

/// Everyone side by side, what they finished, and a way to read at the same time.
struct ReadingRoomView: View {
    @EnvironmentObject private var session: SessionManager
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.today) private var today
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var context
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var together = TogetherStore.shared
    @State private var recommending: Profile?

    var body: some View {
        let me = together.myProfile
        let everyone = [me] + together.friends
        let shelf = everyone.flatMap { $0.events ?? [] }.filter { $0.kind == .finished }.sorted { $0.date < $1.date }
        ScrollView {
            VStack(spacing: 18) {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(everyone) { person in
                            VStack(spacing: 6) {
                                if let start = person.timerStart, Date().timeIntervalSince(start) < SessionState.longTime {
                                    Text(start, style: .timer).monospacedDigit().font(.subheadline.bold())
                                        .padding(.horizontal, 12).padding(.vertical, 6).background(.white, in: .capsule)
                                }
                                Portrait(profile: person, today: today, height: 170, book: true)
                                Text(person.member == me.member ? "You" : person.name).font(.headline)
                                if let title = person.bookTitle {
                                    Text(title).font(.footnote).lineLimit(2).multilineTextAlignment(.center)
                                    ProgressLine(value: person.bookPercent ?? 0).frame(width: 90)
                                }
                                if person.member != me.member {
                                    Button("Recommend a book") { recommending = person }.buttonStyle(.glass).controlSize(.small)
                                }
                            }
                            .frame(width: 164)
                        }
                    }
                }
                Rectangle().fill(Color.wood).frame(height: 14).padding(.horizontal, -16)
                Text("Our shelf lately · \(shelf.count.of("book"))").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                ShelfView(colors: shelf.map { CoverColor(rawValue: $0.color) ?? .tomato }, goal: max(12, shelf.count))
                    .padding(.horizontal, -16)
                Button(session.state == nil ? "Read along" : "Back to your timer", systemImage: "timer") { read() }
                    .buttonStyle(.glassProminent).controlSize(.large)
                    .disabled(session.state == nil && current == nil)
            }
            .padding(16)
        }
        .foregroundStyle(Color.ink)
        .pastel(Pastel.rose, Pastel.roseLow)
        .navigationTitle("Reading room")
        .confirmationDialog("Recommend which book?", isPresented: Binding(get: { recommending != nil }, set: { if !$0 { recommending = nil } }),
                            titleVisibility: .visible) {
            ForEach(books.filter { $0.status != .wantToRead }.prefix(6)) { book in
                Button(book.title) { if let recommending { together.recommend(book, to: recommending.member) } }
            }
        }
    }

    private var current: Book? { Store.currentBook(in: context, settings: settings.value) }

    private func read() {
        if session.state == nil, let current { session.start(current) }
        if let url = URL(string: "readinglog://reading") { openURL(url) }
    }
}
