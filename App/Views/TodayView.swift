import SwiftUI
import SwiftData

struct TodayView: View {
    @Binding var showSession: Bool

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var entries: [ReadingEntry]
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]

    @State private var today = Date()
    @State private var showGallery = false
    @State private var showLog = false
    @State private var showAdd = false
    @State private var finished: Book?
    @State private var justFinished: Book?

    private var stats: Stats { Stats(entries: entries.map(\.info), settings: settings.value) }
    private var reading: [Book] { books.filter { $0.status == .reading } }
    private var current: Book? {
        reading.first { $0.id == settings.value.currentBookID } ?? reading.first
    }
    private var companion: Companion { settings.value.companion }

    var body: some View {
        let stats = stats
        let total = stats.total(on: today)
        let theme = companion.theme
        VStack(spacing: 0) {
            hero(stats.layers(on: today))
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
                quickAdd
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
        .sheet(isPresented: $showGallery) { CompanionGallery() }
        .sheet(isPresented: $showAdd) { NavigationStack { BookSearchView(isSheet: true) } }
        .sheet(isPresented: $showLog, onDismiss: { finished = justFinished; justFinished = nil }) {
            if let current { LogSheet(book: current, seconds: nil) { justFinished = $0 } }
        }
        .finishedAlert($finished)
        // The quick log widget shows different buttons for audiobooks.
        .onChange(of: settings.value.currentBookID) { WidgetRefresh.now() }
        .onChange(of: scenePhase) { if scenePhase == .active { today = Date() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in today = Date() }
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
                    Label("\(streak)", systemImage: "flame.fill")
                        .font(.headline)
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, 14).frame(height: 44)
                        .glassEffect(.regular, in: .capsule)
                        .accessibilityLabel("\(streak) day streak")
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
                    picture.padding(.top, 84).padding(.horizontal, 36).offset(x: companion.artBox.width > 300 ? 8 : 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the picture gallery")
        .accessibilityIdentifier("hero")
    }

    private var quickAdd: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                roundButton { ReadingActions.undoLast(in: context) } label: { Image(systemName: "arrow.uturn.backward") }
                    .accessibilityLabel("Undo last entry")
                    .disabled(!entries.contains { Calendar.current.isDate($0.date, inSameDayAs: today) })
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
                    Button { showLog = true } label: {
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
                    if reading.count > 1 {
                        Menu {
                            Picker("Book", selection: Binding(get: { current.id }, set: { settings.value.currentBookID = $0 })) {
                                ForEach(reading) { Text($0.title).tag($0.id) }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down").font(.headline).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Switch book")
                    }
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
    func finishedAlert(_ book: Binding<Book?>) -> some View {
        alert("You finished \(book.wrappedValue?.title ?? "your book")!",
              isPresented: Binding(get: { book.wrappedValue != nil }, set: { if !$0 { book.wrappedValue = nil } })) {
            Button("Put it on the shelf") {}
        } message: {
            Text("It now has its own spine on this year's shelf.")
        }
    }
}
