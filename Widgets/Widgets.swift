import SwiftUI
import SwiftData
import WidgetKit
import ActivityKit
import AppIntents

struct LogEntry: TimelineEntry {
    var date: Date
    var settings = ReadingSettings()
    var entries: [EntryInfo] = []
    var bookTitle: String?
    var bookPage = 0
    var bookIsAudio = false
    var bookPosition = 0
    var bookColor = CoverColor.tomato
    var shelf: [CoverColor] = []

    var stats: Stats { Stats(entries: entries, settings: settings) }

    static var sample: LogEntry {
        var e = LogEntry(date: Date())
        e.settings.pagesGoal = 50
        e.settings.yearGoal = 24
        let ids = [UUID(), UUID()]
        for (back, a) in [(14, 18), (30, 0), (50, 0), (0, 0), (20, 20), (35, 0), (12, 10)].enumerated() {
            let day = Calendar.current.date(byAdding: .day, value: -back, to: e.date) ?? e.date
            e.entries.append(EntryInfo(date: day, pages: a.0, seconds: 0, bookID: ids[0], color: .teal))
            e.entries.append(EntryInfo(date: day, pages: a.1, seconds: 0, bookID: ids[1], color: .tomato))
        }
        e.bookTitle = "Middlemarch"
        e.bookPage = 392
        e.shelf = [.teal, .tomato, .ink, .blue, .pink, .green, .amber, .plum]
        return e
    }
}

struct LogProvider: TimelineProvider {
    func placeholder(in context: Context) -> LogEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (LogEntry) -> Void) {
        if context.isPreview { completion(.sample); return }
        Task { @MainActor in completion(Self.load()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LogEntry>) -> Void) {
        Task { @MainActor in
            let now = Self.load()
            var tomorrow = now
            tomorrow.date = Stats.nextDay(after: now.date, .current)
            completion(Timeline(entries: [now, tomorrow], policy: .after(tomorrow.date.addingTimeInterval(60))))
        }
    }

    @MainActor static func load() -> LogEntry {
        let context = ModelContext(Store.container)
        var e = LogEntry(date: Date(), settings: SettingsStore.load())
        e.entries = ((try? context.fetch(ReadingEntry.withBooks)) ?? []).map(\.info)
        if let book = Store.currentBook(in: context, settings: e.settings) {
            e.bookTitle = book.title
            e.bookPage = book.currentPage
            e.bookIsAudio = book.isAudio
            e.bookPosition = book.audioPosition
            e.bookColor = book.color
        }
        let finished = BookStatus.finished.rawValue
        let books = (try? context.fetch(FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.statusRaw == finished }))) ?? []
        e.shelf = books.finished(inYearOf: e.date).map(\.color)
        return e
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Today", provider: LogProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Today")
            .description("Your picture, filling as you read.")
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}

struct TodayWidgetView: View {
    var entry: LogEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let stats = entry.stats
        let total = stats.total(on: entry.date)
        let companion = entry.settings.companion
        let unit = entry.settings.unit.title.lowercased()
        switch family {
        case .accessoryCircular:
            Gauge(value: stats.fraction(on: entry.date)) { Image(systemName: "book") } currentValueLabel: { Text("\(total)") }
                .gaugeStyle(.accessoryCircularCapacity)
                .containerBackground(.clear, for: .widget)
        case .accessoryInline:
            Text("\(total) of \(entry.settings.dailyGoal) \(unit)").containerBackground(.clear, for: .widget)
        default:
            ZStack(alignment: .topLeading) {
                if companion.kind != .scene {
                    CompanionView(companion: companion, layers: stats.layers(on: entry.date))
                        .padding(.leading, 34).padding(.top, 26)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .offset(x: 10, y: 14)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(total)").font(.system(size: 36, weight: .heavy, design: .rounded))
                    Text("of \(entry.settings.dailyGoal)").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Color.ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(for: .widget) {
                if companion.kind == .scene {
                    CompanionView(companion: companion, layers: stats.layers(on: entry.date))
                } else { companion.theme.ground }
            }
        }
    }
}

struct QuickLogWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickLog", provider: LogProvider()) { entry in
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.bookTitle ?? "Add a book").font(.headline).lineLimit(2)
                if entry.bookTitle != nil {
                    Text(entry.bookIsAudio ? "\(entry.bookPosition.hoursMinutes) in" : "Page \(entry.bookPage)").font(.subheadline.weight(.medium))
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ForEach(entry.settings.quickAmounts(audio: entry.bookIsAudio).suffix(2), id: \.self) { amount in
                        Button(intent: QuickLogIntent(amount: amount)) {
                            Text("+\(amount)").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                                .background(.white.opacity(0.35), in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add \(amount) \(entry.bookIsAudio ? "minutes of listening" : entry.settings.unit.title.lowercased())")
                    }
                }
            }
            .foregroundStyle(entry.bookColor.text)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(entry.bookColor.color, for: .widget)
        }
        .configurationDisplayName("Quick log")
        .description("Add to the book you are reading.")
        .supportedFamilies([.systemSmall])
    }
}

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Week", provider: LogProvider()) { entry in
            let stats = entry.stats
            VStack(spacing: 10) {
                HStack {
                    Text("Last 7 days")
                    Spacer()
                    Label(stats.streak(today: entry.date).of("day"), systemImage: "flame.fill").foregroundStyle(Color.accentColor)
                }
                .font(.headline)
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { i in
                        let day = Calendar.current.date(byAdding: .day, value: i - 6, to: entry.date) ?? entry.date
                        let picture = entry.settings.companion(on: day)
                        VStack(spacing: 3) {
                            CompanionView(companion: picture, layers: stats.layers(on: day), detail: .none, base: Color(.systemGray5))
                                .frame(height: 50)
                                .clipShape(.rect(cornerRadius: picture.kind == .scene ? 9 : 0))
                            Text(day, format: .dateTime.weekday(.narrow)).font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .containerBackground(Color(.secondarySystemGroupedBackground), for: .widget)
        }
        .configurationDisplayName("Week")
        .description("Seven days of pictures and your streak.")
        .supportedFamilies([.systemMedium])
    }
}

struct ShelfWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Shelf", provider: LogProvider()) { entry in
            VStack(alignment: .leading, spacing: 0) {
                Text("Books in \(entry.date.formatted(.dateTime.year()))").font(.subheadline.weight(.semibold))
                Text("\(entry.shelf.count) of \(entry.settings.yearGoal)").font(.system(size: 38, weight: .heavy, design: .rounded))
                Spacer(minLength: 8)
                HStack(alignment: .bottom, spacing: 3) {
                    // The newest books, up to what fits on one shelf.
                    ForEach(Array(entry.shelf.suffix(14).enumerated()), id: \.offset) { i, color in
                        RoundedRectangle(cornerRadius: 3).fill(color.color)
                            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.55)).frame(height: 3).padding(.top, 14) }
                            .frame(maxWidth: 28).frame(height: 130 + CGFloat((i * 7) % 5) * 9)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(Color.wood).frame(height: 10).padding(.horizontal, -20)
            }
            .foregroundStyle(Color.ink)
            .containerBackground(Color.sun, for: .widget)
        }
        .configurationDisplayName("Shelf")
        .description("The books you finished this year.")
        .supportedFamilies([.systemLarge])
    }
}

/// A Lock Screen button that starts the timer.
struct StartWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Start", provider: LogProvider()) { entry in
            Button(intent: StartSessionIntent(audio: entry.bookIsAudio)) {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 2) {
                        Image(systemName: entry.bookIsAudio ? "headphones" : "play.fill").font(.title3)
                        Text(entry.bookIsAudio ? "Listen" : "Read").font(.caption2.bold())
                    }
                }
                .clipShape(.circle)
            }
            .buttonStyle(.plain)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Start timer")
        .description("One tap starts the timer for your book.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct StartReadingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "StartReading") {
            ControlWidgetButton(action: StartSessionIntent(audio: false)) { Label("Start reading", systemImage: "timer") }
        }
        .displayName("Start reading")
        .description("Starts the timer for the book you are reading.")
    }
}

struct StartListeningControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "StartListening") {
            ControlWidgetButton(action: StartSessionIntent(audio: true)) { Label("Start listening", systemImage: "headphones") }
        }
        .displayName("Start listening")
        .description("Starts the timer for your audiobook.")
    }
}

struct SessionActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReadingAttributes.self) { context in
            let state = context.state
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 4).fill((CoverColor(rawValue: state.colorRaw) ?? .tomato).color).frame(width: 34, height: 50)
                    VStack(alignment: .leading) {
                        Text(state.title).font(.headline).lineLimit(1)
                        Text(state.isRunning ? state.author : "Paused").font(.subheadline).lineLimit(1)
                    }
                    Spacer()
                    SessionClock(state: state).font(.system(.largeTitle, design: .rounded, weight: .bold))
                }
                HStack(spacing: 10) {
                    Button(intent: ToggleSessionIntent()) {
                        Text(state.isRunning ? "Pause" : "Resume").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.ink.opacity(0.12), in: .capsule)
                    }
                    Link(destination: URL(string: "readinglog://finish")!) {
                        Text("Finish").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.ink, in: .capsule)
                    }
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(Color.ink)
            .padding(16)
            .activityBackgroundTint(Color.sun.opacity(0.85))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Label(context.state.title, systemImage: context.state.symbol).font(.headline).lineLimit(1) }
                DynamicIslandExpandedRegion(.trailing) { SessionClock(state: context.state).font(.title2.bold()) }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Button(context.state.isRunning ? "Pause" : "Resume", intent: ToggleSessionIntent())
                        Link("Finish", destination: URL(string: "readinglog://finish")!)
                    }
                    .font(.headline)
                }
            } compactLeading: {
                Image(systemName: context.state.symbol).foregroundStyle(Color.sun)
            } compactTrailing: {
                SessionClock(state: context.state).frame(maxWidth: 52)
            } minimal: {
                Image(systemName: context.state.symbol).foregroundStyle(Color.sun)
            }
            .widgetURL(URL(string: "readinglog://session"))
        }
    }
}

struct SessionClock: View {
    var state: SessionState
    var body: some View {
        Group {
            if let start = state.clockStart {
                Text(timerInterval: start...start.addingTimeInterval(12 * 3600), countsDown: false)
            } else {
                Text(state.accumulated.clock)
            }
        }
        .monospacedDigit().multilineTextAlignment(.trailing)
    }
}

@main
struct ReadingLogWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        QuickLogWidget()
        WeekWidget()
        ShelfWidget()
        StartWidget()
        SessionActivity()
        StartReadingControl()
        StartListeningControl()
    }
}
