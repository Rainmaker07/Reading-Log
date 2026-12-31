import SwiftUI
import SwiftData

struct JourneyView: View {
    enum Span: String, CaseIterable { case week = "Week", month = "Month", year = "Year" }
    struct Day: Identifiable { var date: Date; var id: Date { date } }

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var now
    @Query private var books: [Book]
    @State private var span = Span.month
    @State private var anchor = Date()
    @State private var selected: Day?
    @State private var showWrapped = false

    private let calendar = Calendar.current
    private var component: Calendar.Component {
        switch span { case .week: .weekOfYear; case .month: .month; case .year: .year }
    }
    private var interval: DateInterval { calendar.dateInterval(of: component, for: anchor) ?? DateInterval() }
    private var title: String {
        switch span {
        case .week: interval.start.formatted(.dateTime.day().month()) + " to " + interval.end.addingTimeInterval(-1).formatted(.dateTime.day().month())
        case .month: anchor.formatted(.dateTime.month(.wide).year())
        case .year: anchor.formatted(.dateTime.year())
        }
    }

    var body: some View {
        let recap = Recap(stats, in: interval, today: now)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Period", selection: $span) {
                        ForEach(Span.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(title).font(.title3.bold())
                                Spacer()
                                Button("Earlier", systemImage: "chevron.left") { move(-1) }
                                Button("Later", systemImage: "chevron.right") { move(1) }.disabled(interval.end > now)
                            }
                            .labelStyle(.iconOnly).font(.headline)
                            if span == .year { yearBars } else { dayGrid }
                            totals(recap)
                        }
                    }
                    if span != .week, !recap.isEmpty || !books.finishes(in: interval).isEmpty { wrappedButton }
                    stackCard
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Journey")
            .sheet(item: $selected) { DayDetail(day: $0.date).closesForSession() }
            .fullScreenCover(isPresented: $showWrapped) {
                WrappedView(recap: recap, title: title, finishes: books.finishes(in: interval),
                            read: recap.books.compactMap { time in
                                books.first { $0.id == time.id }.map { WrappedView.ReadBook(book: $0, time: time) }
                            }).closesForSession()
            }
            .onChange(of: now) { old, new in
                // Someone looking at the current month moves along with it.
                if calendar.isDate(anchor, equalTo: old, toGranularity: component) { anchor = new }
            }
        }
    }

    private func move(_ by: Int) {
        anchor = calendar.date(byAdding: component, value: by, to: anchor) ?? anchor
    }

    private var days: [Date] {
        var all: [Date] = []
        var day = interval.start
        while day < interval.end {
            all.append(day)
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? interval.end
        }
        return all
    }

    private var wrappedButton: some View {
        Button { showWrapped = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "sparkles").font(.title2.bold())
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(title) wrapped").font(.headline)
                    Text(interval.end > now ? "Your reading so far, to look back on and share" : "Look back on it, and share it").font(.subheadline)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.headline)
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(CoverColor.plum.color, in: .rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("wrapped")
    }

    private var dayGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let lead = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(0..<7, id: \.self) { i in
                Text(symbols[(calendar.firstWeekday - 1 + i) % 7]).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            ForEach(0..<lead, id: \.self) { i in Color.clear.frame(height: 1).id("blank\(i)") }
            ForEach(days, id: \.self) { day in
                let picture = settings.value.companion(on: day)
                let today = calendar.isDate(day, inSameDayAs: now)
                let future = day > now
                Button { selected = Day(date: day) } label: {
                    VStack(spacing: 2) {
                        CompanionView(companion: picture, layers: stats.layers(on: day), detail: .none,
                                      base: Color(future ? .systemGray6 : .systemGray5))
                            .frame(height: 42)
                            .clipShape(.rect(cornerRadius: picture.kind == .scene ? 9 : 0))
                        Text(day, format: .dateTime.day()).font(.caption.weight(today ? .heavy : .medium))
                            .foregroundStyle(today ? Color.accentColor : future ? Color.secondary : Color.primary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(future)
                .accessibilityLabel("\(day.formatted(.dateTime.day().month(.wide))), \(stats.total(on: day)) \(stats.goal(on: day).unit.title.lowercased())")
            }
        }
    }

    private var yearBars: some View {
        let sums = stats.monthTotals(inYearOf: anchor)
        let months = sums.indices.compactMap { calendar.date(byAdding: .month, value: $0, to: interval.start) }
        let top = max(1, sums.max() ?? 1)
        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(months.enumerated()), id: \.offset) { i, month in
                VStack(spacing: 4) {
                    Spacer(minLength: 0)
                    if sums[i] > 0 { Text(sums[i], format: .number.notation(.compactName)).font(.caption2).lineLimit(1).minimumScaleFactor(0.7) }
                    RoundedRectangle(cornerRadius: 5).fill(sums[i] > 0 ? CoverColor.tomato.color : Color(.systemGray5))
                        .frame(height: max(4, 130 * CGFloat(sums[i]) / CGFloat(top)))
                    Text(month, format: .dateTime.month(.narrow)).font(.caption)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel("\(month.formatted(.dateTime.month(.wide))), \(sums[i]) \(settings.value.unit.title.lowercased())")
            }
        }
        .frame(height: 180)
    }

    private func totals(_ recap: Recap) -> some View {
        HStack {
            figure("\(recap.pages)", "pages")
            figure(recap.readingSeconds.hoursMinutes, "reading")
            if recap.listeningSeconds > 0 { figure(recap.listeningSeconds.hoursMinutes, "listening") }
            figure("\(recap.daysRead)", recap.daysRead == 1 ? "day" : "days")
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.system(.title2, design: .rounded, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var stackCard: some View {
        let done = Array(books.finished(inYearOf: now, calendar: calendar).reversed())
        let thickness = done.map { 0.3 + Double($0.stackPages) * 0.005 }
        let height = thickness.reduce(0, +)
        return HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(Int(height)) cm").font(.system(size: 34, weight: .heavy, design: .rounded))
                Text(StackMilestone.message(height: height))
                    .font(.subheadline)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 18)
            VStack(spacing: 0) {
                ForEach(Array(done.prefix(16).enumerated()), id: \.offset) { i, book in
                    RoundedRectangle(cornerRadius: 2).fill(book.color.color)
                        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.3)).frame(height: 2) }
                        .frame(width: 92 + CGFloat((i * 13) % 5) * 6, height: min(16, max(6, CGFloat(book.stackPages) / 45)))
                        .offset(x: CGFloat((i * 7) % 13) - 6)
                }
            }
            CompanionView(companion: .cat, layers: [], detail: .glasses, base: .ink).frame(width: 78)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18)
        .frame(minHeight: 170)
        .padding(.bottom, 12)
        .background(alignment: .bottom) { Rectangle().fill(Color.wood).frame(height: 12) }
        .background(Color.sun)
        .clipShape(.rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }
}

struct StackMilestone {
    var name: String
    var height: Double
    /// Rounded, everyday heights in centimetres.
    static let all = [StackMilestone(name: "a robin", height: 14), StackMilestone(name: "a sitting cat", height: 46),
                      StackMilestone(name: "a big dog", height: 75), StackMilestone(name: "an emperor penguin", height: 110),
                      StackMilestone(name: "a grown-up", height: 170), StackMilestone(name: "an elephant", height: 320),
                      StackMilestone(name: "a giraffe", height: 500), StackMilestone(name: "a house", height: 900)]

    /// What to say under a stack this many centimetres tall.
    static func message(height: Double) -> String {
        guard height > 0 else { return "Finish a book to start this year's stack." }
        guard let next = all.first(where: { $0.height > height }) else {
            return "of books this year, more or less. Your stack is taller than a house!"
        }
        return "of books this year, more or less. \(max(1, Int((next.height - height).rounded(.up)))) cm more and your stack is as tall as \(next.name)."
    }
}

struct DayDetail: View {
    let day: Date
    private let key: String
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.stats) private var stats
    @EnvironmentObject private var settings: SettingsStore
    @Query private var entries: [ReadingEntry]
    @State private var editing: EntryEditor.Kind?

    init(day: Date) {
        self.day = day
        let key = Stats.dayKey(day, .current)
        self.key = key
        _entries = Query(filter: #Predicate<ReadingEntry> { $0.dayKey == key }, sort: \.date)
    }

    private var weekday: Int { Calendar.current.component(.weekday, from: day) }

    var body: some View {
        let goal = stats.goal(on: day)
        NavigationStack {
            List {
                VStack(spacing: 8) {
                    CompanionView(companion: settings.value.companion(on: day), layers: stats.layers(on: day), base: Color(.systemGray5))
                        .frame(height: 170)
                    Text("\(stats.total(on: day)) of \(goal.amount) \(goal.unit.title.lowercased())").font(.headline)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                Section {
                    ForEach(entries) { entry in
                        Button { editing = .edit(entry) } label: { EntryRow(entry: entry) }.buttonStyle(.plain)
                    }
                    .onDelete { offsets in offsets.map { entries[$0] }.forEach { ReadingActions.delete($0, in: context) } }
                    Button("Add reading", systemImage: "plus") { editing = .add(day) }
                } footer: { if !entries.isEmpty { Text("Tap an entry to change it, or swipe to delete it.") } }
                Section {
                    if settings.value.restWeekdays.contains(weekday) {
                        Text("Every \(day.formatted(.dateTime.weekday(.wide))) is a rest day").foregroundStyle(.secondary)
                    } else {
                        Toggle("Rest day", isOn: Binding(
                            get: { settings.value.restDays.contains(key) },
                            set: { if $0 { settings.value.restDays.insert(key) } else { settings.value.restDays.remove(key) } }))
                    }
                } footer: { Text("A rest day never breaks your streak.") }
            }
            .navigationTitle(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .presentationDetents([.large])
        .sheet(item: $editing) { EntryEditor($0).closesForSession() }
    }
}
