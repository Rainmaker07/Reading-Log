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
        let everyone: [Profile] = [me] + together.friends
        let shelf: [Profile.Event] = finished(everyone)
        let colors: [CoverColor] = shelf.map { CoverColor(rawValue: $0.color) ?? .tomato }
        ScrollView {
            VStack(spacing: 18) {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(everyone) { column($0, isMe: $0.member == me.member) }
                    }
                }
                Rectangle().fill(Color.wood).frame(height: 14).padding(.horizontal, -16)
                Text("Our shelf lately · \(shelf.count.of("book"))").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                ShelfView(colors: colors, goal: max(12, shelf.count))
                    .padding(.horizontal, -16)
                Button(session.state == nil ? "Read along" : "Back to your timer", systemImage: "timer") { read() }
                    .inkButton().controlSize(.large)
                    .disabled(session.state == nil && current == nil)
            }
            .padding(16)
        }
        .foregroundStyle(Color.ink)
        .pastel(Pastel.rose, Pastel.roseLow)
        .navigationTitle("Reading room")
        .keepsTogetherFresh()
        .confirmationDialog("Recommend which book?", isPresented: isRecommending,
                            titleVisibility: .visible) {
            ForEach(books.filter { $0.status == .reading || $0.status == .finished }.prefix(6)) { book in
                Button(book.title) { if let recommending { together.recommend(book, to: recommending.member) } }
            }
        }
    }

    private var isRecommending: Binding<Bool> {
        Binding(get: { recommending != nil }, set: { (shown: Bool) in if !shown { recommending = nil } })
    }

    private func column(_ person: Profile, isMe: Bool) -> some View {
        VStack(spacing: 6) {
            // A timer running for hours was probably forgotten.
            if let start = person.timerStart, Date().timeIntervalSince(start) < SessionState.longTime {
                Text(start, style: .timer).monospacedDigit().font(.subheadline.bold())
                    .padding(.horizontal, 12).padding(.vertical, 6).background(.white, in: .capsule)
            }
            Portrait(profile: person, today: today, height: 170, book: true)
            Text(isMe ? "You" : person.name).font(.headline)
            if let title = person.bookTitle {
                HStack(spacing: 4) {
                    if let isAudio = person.bookAudio { FormatBadge(isAudio: isAudio) }
                    Text(title).font(.footnote).lineLimit(2).multilineTextAlignment(.center)
                }
                ProgressLine(value: person.bookPercent ?? 0).frame(width: 90)
            }
            if !isMe {
                Button("Recommend a book") { recommending = person }.buttonStyle(.glass).controlSize(.small)
            }
        }
        .frame(width: 164)
    }

    private func finished(_ everyone: [Profile]) -> [Profile.Event] {
        var all: [Profile.Event] = []
        for person in everyone {
            for event in person.events ?? [] where event.kind == .finished { all.append(event) }
        }
        return all.sorted { (first: Profile.Event, second: Profile.Event) -> Bool in first.date < second.date }
    }

    private var current: Book? { Store.currentBook(in: context, settings: settings.value) }

    private func read() {
        if session.state == nil, let current { session.start(current) }
        if let url = URL(string: "readinglog://reading") { openURL(url) }
    }
}
