import SwiftUI
import SwiftData

struct SessionView: View {
    @Binding var finishRequested: Bool

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.stats) private var stats
    @Query private var books: [Book]
    @State private var logging: Book?
    @State private var confirmDiscard = false
    @State private var asksIfReading = false
    @State private var finished: Book?
    @State private var rating: Book?
    @State private var isRating = false
    @State private var saved = false
    @State private var justFinished: Book?

    private var book: Book? { books.first { $0.id == session.state?.bookID } }

    private func layers(at now: Date, elapsed: TimeInterval, stats: Stats, speed: Double?) -> [FillLayer] {
        guard let book else { return stats.layers(on: now) }
        let pages = book.isAudio ? 0 : Int(elapsed / 3600 * (speed ?? 40))
        return stats.layers(on: now, running: EntryInfo(date: now, pages: pages, seconds: Int(elapsed), bookID: book.id,
                                                        color: book.color, isAudio: book.isAudio))
    }

    var body: some View {
        // Worked out here, as everything inside the timeline runs every second.
        let speed = stats.pagesPerHour()
        TimelineView(.periodic(from: .now, by: 1)) { time in
            let elapsed = session.state?.elapsed(at: time.date) ?? 0
            VStack(spacing: 24) {
                HStack {
                    Button { close() } label: { Image(systemName: "chevron.down").font(.headline).frame(width: 44, height: 44) }
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityLabel("Back to Today")
                    Spacer()
                    Text(session.state?.title ?? "").font(.headline).lineLimit(1)
                    Spacer()
                    Button { confirmDiscard = true } label: { Image(systemName: "trash").font(.headline).frame(width: 44, height: 44) }
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityLabel("Discard session")
                }
                picture(layers(at: time.date, elapsed: elapsed, stats: stats, speed: speed))
                VStack(spacing: 6) {
                    Text(elapsed.clock)
                        .font(.system(size: 76, weight: .bold, design: .rounded)).monospacedDigit()
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text(hint(elapsed, speed)).foregroundStyle(.white.opacity(0.85))
                }
                HStack(spacing: 12) {
                    Button { session.toggle() } label: {
                        Label(session.state?.isRunning == true ? "Pause" : "Resume",
                              systemImage: session.state?.isRunning == true ? "pause.fill" : "play.fill")
                            .font(.headline).frame(maxWidth: .infinity).frame(height: 60)
                    }
                    .glassEffect(.regular.interactive(), in: .capsule)
                    Button { finish() } label: {
                        Label("Finish", systemImage: "checkmark").font(.headline)
                            .foregroundStyle(Color.ink).frame(maxWidth: .infinity).frame(height: 60)
                    }
                    .glassEffect(.regular.tint(.sun).interactive(), in: .capsule)
                    .accessibilityIdentifier("finishSession")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: 0x0B3B3E), ignoresSafeAreaEdges: .all)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .confirmationDialog("Discard this session?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { session.end(); close() }
        } message: { Text("The time won't be added to your log.") }
        .confirmationDialog("Still reading?", isPresented: $asksIfReading, titleVisibility: .visible) {
            Button("Yes, keep going") { session.confirm() }
            Button("No, I stopped") { finish() }
        } message: { Text("The timer has been running for \(Int(session.state?.elapsed(at: Date()) ?? 0).hoursMinutes). You can correct the time when you log it.") }
        .sheet(item: $logging, onDismiss: afterLog) { book in
            LogSheet(book: book, seconds: Int(session.state?.elapsed(at: Date()) ?? 0)) { done in
                saved = true
                justFinished = done
            }
        }
        .finishedAlert($finished) { book in
            isRating = true
            rating = book
        }
        // Leaves once the book is on the shelf, or once you are done rating it.
        .onChange(of: finished == nil) { if finished == nil, !isRating { close() } }
        .sheet(item: $rating, onDismiss: close) { BookPage(book: $0) }
        .onAppear { if finishRequested { finish() } else { askIfForgotten() } }
        .onChange(of: scenePhase) { if scenePhase == .active { askIfForgotten() } }
        .onChange(of: finishRequested) { if finishRequested { finish() } }
    }

    private func picture(_ layers: [FillLayer]) -> some View {
        let c = settings.value.companion
        return ZStack {
            Circle().fill(Color(hex: 0x1F7472))
            CompanionView(companion: c, layers: layers, book: c.kind == .creature ? book?.color : nil, wavy: session.state?.isRunning == true)
                .frame(maxWidth: 260, maxHeight: 290)
                .clipShape(.rect(cornerRadius: c.kind == .scene ? 40 : 0))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func hint(_ elapsed: TimeInterval, _ speed: Double?) -> String {
        guard session.state?.isRunning == true else { return "Paused" }
        if let book, book.isAudio {
            let heard = book.audioPosition + Int(elapsed * book.speed)
            let place = book.audioLength > 0 ? min(book.audioLength, heard) : heard
            return "About \(place.hoursMinutes)\(book.audioLength > 0 ? " of \(book.audioLength.hoursMinutes)" : "") at \(book.speed.formatted())×"
        }
        guard let speed, elapsed >= 60 else { return "Enjoy your book" }
        return "About \(Int(elapsed / 3600 * speed).of("page")) at your usual speed"
    }

    private func askIfForgotten() {
        if logging == nil, !finishRequested, session.state?.isForgotten(at: Date()) == true { asksIfReading = true }
    }

    private func finish() {
        finishRequested = false
        guard let book else { session.end(); close(); return }
        session.pause()
        logging = book
    }

    /// Runs once the sheet has gone, so the alert has somewhere to appear.
    private func afterLog() {
        guard saved else { return }
        saved = false
        if let justFinished { finished = justFinished } else { close() }
    }

    private func close() {
        finishRequested = false
        dismiss()
    }
}
