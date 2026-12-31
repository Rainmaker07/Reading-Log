import SwiftUI
import SwiftData

struct TodayView: View {
    @Binding var showSession: Bool

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]

    @State private var showGallery = false
    @State private var showStreak = false
    @State private var logging: Book?
    @State private var showAdd = false
    @State private var showBooks = false
    /// Set in the book sheet, and acted on once that has closed.
    @State private var wantsAdd = false
    @State private var finished: Book?
    @State private var justFinished: Book?
    @State private var rating: Book?
    @State private var celebration = 0

    private var reading: [Book] { books.filter { $0.status == .reading } }
    private var current: Book? {
        reading.first { $0.id == settings.value.currentBookID } ?? reading.first
    }
    private var companion: Companion { settings.value.companion }

    var body: some View {
        let total = stats.total(on: today)
        let theme = companion.theme
        VStack(spacing: 0) {
            hero(stats.layers(on: today))
                .celebrates(celebration)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .top) { header(streak: stats.streak(today: today)) }
            VStack(spacing: 16) {
                VStack(spacing: 0) {
                    Text(total, format: .number)
                        .font(.system(size: 60, weight: .heavy, design: .rounded))
                        .contentTransition(.numericText(value: Double(total)))
                        .animation(.snappy, value: total)
                        .accessibilityIdentifier("total")
                    Text(total >= settings.value.dailyGoal ? companion.fullMessage
                         : "of \(settings.value.dailyGoal) \(settings.value.unit.title.lowercased())")
                        .font(.headline)
                }
                .foregroundStyle(theme.lowerText)
                .accessibilityElement(children: .contain)
                quickAdd(canUndo: stats.hasRead(on: today))
                bookRow
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .background(theme.lower, ignoresSafeAreaEdges: .all)
            // Dark ground gets dark glass with white text, so labels always read.
            .environment(\.colorScheme, theme.isLowerDark ? .dark : .light)
        }
        .background(theme.ground, ignoresSafeAreaEdges: .all)
        .animation(.smooth, value: companion)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .environment(\.colorScheme, .light)
        .sensoryFeedback(.impact(weight: .light), trigger: total)
        .sensoryFeedback(.success, trigger: total >= settings.value.dailyGoal) { _, now in now }
        .sheet(isPresented: $showGallery) { CompanionGallery().closesForSession() }
        .sheet(isPresented: $showStreak) { StreakView().closesForSession() }
        .sheet(isPresented: $showAdd) { NavigationStack { BookSearchView() }.closesForSession() }
        .sheet(item: $logging, onDismiss: { finished = justFinished; justFinished = nil }) { book in
            LogSheet(book: book, seconds: nil) { justFinished = $0 }.closesForSession()
        }
        .sheet(item: $rating) { BookPage(book: $0).closesForSession() }
        .sheet(isPresented: $showBooks, onDismiss: { showAdd = wantsAdd; wantsAdd = false }) {
            BookSwitcher(theme: companion.theme, books: reading, currentID: current?.id) {
                settings.value.currentBookID = $0
                showBooks = false
            } add: {
                wantsAdd = true
                showBooks = false
            }
            .closesForSession()
        }
        .finishedAlert($finished) { rating = $0 }
        .onChange(of: total) { old, new in
            if old < settings.value.dailyGoal, new >= settings.value.dailyGoal { celebration += 1 }
        }
    }

    private func header(streak: Int) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Today").font(.largeTitle.bold())
                Text(today, format: .dateTime.weekday(.wide).day().month(.wide)).font(.callout.weight(.medium))
            }
            .foregroundStyle(Color.ink)
            Spacer()
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Button { showStreak = true } label: {
                        Label("\(streak)", systemImage: "flame.fill")
                            .font(.headline)
                            .labelStyle(.titleAndIcon)
                            .padding(.horizontal, 14).frame(height: 44)
                            // Without this a tap between the flame and the number misses.
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .accessibilityLabel("\(streak) day streak")
                    .accessibilityIdentifier("streak")
                    Button { showGallery = true } label: {
                        Image(systemName: "paintpalette.fill").font(.headline).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Choose a picture")
                }
            }
            .foregroundStyle(Color.ink)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    @ViewBuilder private func hero(_ layers: [FillLayer]) -> some View {
        let picture = CompanionView(companion: companion, layers: layers,
                                    book: companion.kind == .creature ? current?.color : nil, wavy: true)
        Button { showGallery = true } label: {
            if companion.kind == .scene {
                picture.ignoresSafeArea(edges: .top)
            } else {
                ZStack(alignment: .bottom) {
                    if companion.kind == .creature {
                        // The hill the creature sits on.
                        Ellipse().fill(companion.theme.lower)
                            .frame(height: 120)
                            .padding(.horizontal, -60)
                            .offset(y: 60)
                    }
                    picture.padding(.top, 84).padding(.horizontal, 36).offset(x: companion.kind == .creature && companion.artBox.width > 300 ? 8 : 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the picture gallery")
        .accessibilityIdentifier("hero")
    }

    private func quickAdd(canUndo: Bool) -> some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                roundButton { ReadingActions.undoLast(in: context) } label: { Image(systemName: "arrow.uturn.backward") }
                    .accessibilityLabel("Undo last entry")
                    .disabled(!canUndo)
                let audio = current?.isAudio == true
                let unit = audio ? "minutes of listening" : settings.value.unit.title.lowercased()
                ForEach(settings.value.quickAmounts(audio: audio), id: \.self) { amount in
                    roundButton { add(amount) } label: { Text("+\(amount)") }
                        .accessibilityLabel("Add \(amount) \(unit)")
                        .accessibilityIdentifier("add\(amount)")
                        .disabled(current == nil && settings.value.unit == .pages)
                }
                Button {
                    if session.state == nil, let current { session.start(current) }
                    if session.state != nil { showSession = true } else { showAdd = true }
                } label: {
                    Image(systemName: session.state == nil ? "timer" : session.state?.isAudio == true ? "headphones" : "book.pages.fill")
                        .font(.title3.weight(.semibold)).foregroundStyle(companion.theme.isLowerDark ? Color.ink : .white)
                        .frame(maxWidth: .infinity).frame(height: 52)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(companion.theme.isLowerDark ? .sun : .ink).interactive(), in: .capsule)
                .accessibilityLabel(session.state == nil ? (current?.isAudio == true ? "Start a listening session" : "Start a reading session") : "Return to your session")
                .accessibilityIdentifier("timer")
            }
        }
    }

    private func roundButton(_ action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label().font(.title3.bold()).frame(maxWidth: .infinity).frame(height: 52)
        }
        .buttonStyle(.plain)
        .foregroundStyle(companion.theme.lowerText)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    @ViewBuilder private var bookRow: some View {
        Group {
            if let current {
                HStack(spacing: 14) {
                    Button { logging = current } label: {
                        HStack(spacing: 14) {
                            CoverView(book: current, width: 42)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(current.title).font(.headline).lineLimit(1)
                                Text(current.placeText).font(.subheadline)
                                ProgressLine(value: current.progress, color: companion.theme.lowerText).padding(.top, 3)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Set where you are up to")
                    .accessibilityIdentifier("currentBook")
                    Button { showBooks = true } label: {
                        Image(systemName: "chevron.up.chevron.down").font(.headline).frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Switch book")
                }
            } else {
                Button { showAdd = true } label: {
                    Label("Add a book to start", systemImage: "plus").font(.headline).frame(maxWidth: .infinity, minHeight: 63)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(companion.theme.lowerText)
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }

    private func add(_ amount: Int) {
        let book = current
        if let entry = QuickLog.add(amount), entry.finishedBook { finished = book }
    }
}

extension View {
    func finishedAlert(_ book: Binding<Book?>, rate: ((Book) -> Void)?) -> some View {
        alert("You finished \(book.wrappedValue?.title ?? "your book")!",
              isPresented: Binding(get: { book.wrappedValue != nil }, set: { if !$0 { book.wrappedValue = nil } })) {
            Button("Put it on the shelf") {}
            if let rate, let done = book.wrappedValue { Button("Rate it") { rate(done) } }
        } message: {
            Text("It now has its own spine on this year's shelf.")
        }
    }
}
