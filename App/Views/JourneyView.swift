import SwiftUI
import SwiftData

struct JourneyView: View {
    enum Span: String, CaseIterable { case week = "Week", month = "Month", year = "Year" }
    struct Day: Identifiable { var date: Date; var id: Date { date } }

    @EnvironmentObject private var settings: SettingsStore
    @Query private var entries: [ReadingEntry]
    @Query private var books: [Book]
    @State private var span = Span.month
    @State private var anchor = Date()
    @State private var selected: Day?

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
        let stats = Stats(entries: entries.map(\.info), settings: settings.value)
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
                                Button("Later", systemImage: "chevron.right") { move(1) }.disabled(interval.end > Date())
                            }
                            .labelStyle(.iconOnly).font(.headline)
                            if span == .year { yearBars(stats) } else { dayGrid(stats) }
                            totals
                        }
                    }
                    stackCard
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Journey")
            .sheet(item: $selected) { DayDetail(day: $0.date) }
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

    private func dayGrid(_ stats: Stats) -> some View {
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
                let today = calendar.isDateInToday(day)
                let future = day > Date()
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
                .accessibilityLabel("\(day.formatted(.dateTime.day().month(.wide))), \(stats.total(on: day)) \(settings.value.unit.title.lowercased())")
            }
        }
    }

    private func yearBars(_ stats: Stats) -> some View {
        let months = (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: interval.start) }
        let sums = months.map { m in
            Int(stats.entries.filter { calendar.isDate($0.date, equalTo: m, toGranularity: .month) }.reduce(0) { $0 + $1.amount(settings.value) })
        }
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

    private var totals: some View {
        let inside = entries.filter { $0.date >= interval.start && $0.date < interval.end }
        let daysRead = Set(inside.map { calendar.startOfDay(for: $0.date) }).count
        let reading = inside.filter { !$0.isAudio }.reduce(0) { $0 + $1.seconds }
        let listening = inside.filter(\.isAudio).reduce(0) { $0 + $1.seconds }
        return HStack {
            figure("\(inside.reduce(0) { $0 + $1.pages })", "pages")
            figure(reading.hoursMinutes, "reading")
            if listening > 0 { figure(listening.hoursMinutes, "listening") }
            figure("\(daysRead)", daysRead == 1 ? "day" : "days")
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
        let done = books.filter { b in b.status == .finished && b.finishedAt.map { calendar.isDate($0, equalTo: Date(), toGranularity: .year) } == true }
            .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
        let thickness = done.map { 0.3 + Double($0.stackPages) * 0.005 }
        let height = thickness.reduce(0, +)
        let next = StackMilestone.all.first { $0.height > height } ?? StackMilestone.all[StackMilestone.all.count - 1]
        return HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(Int(height)) cm").font(.system(size: 34, weight: .heavy, design: .rounded))
                Text(done.isEmpty ? "Finish a book to start this year's stack."
                     : "of books this year, more or less. \(max(1, Int((next.height - height).rounded(.up)))) cm more and your stack is as tall as \(next.name).")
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
}

struct DayDetail: View {
    let day: Date
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: SettingsStore
    @Query private var entries: [ReadingEntry]

    init(day: Date) {
        self.day = day
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        _entries = Query(filter: #Predicate<ReadingEntry> { $0.date >= start && $0.date < end }, sort: \.date)
    }

    var body: some View {
        NavigationStack {
            List {
                CompanionView(companion: settings.value.companion(on: day),
                              layers: Stats(entries: entries.map(\.info), settings: settings.value).layers(on: day),
                              base: Color(.systemGray5))
                    .frame(height: 170).frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                Section {
                    ForEach(entries) { entry in
                        HStack(spacing: 12) {
                            Circle().fill(entry.info.color.color).frame(width: 14)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.book?.title ?? "No book").font(.headline)
                                Text(summary(entry)).font(.subheadline).foregroundStyle(.secondary)
                                if !entry.note.isEmpty { Text(entry.note).font(.callout).italic() }
                            }
                        }
                    }
                    .onDelete { offsets in offsets.map { entries[$0] }.forEach { ReadingActions.delete($0, in: context) } }
                    if entries.isEmpty { Text("Nothing logged").foregroundStyle(.secondary) }
                } footer: { if !entries.isEmpty { Text("Swipe an entry to delete it.") } }
            }
            .navigationTitle(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func summary(_ e: ReadingEntry) -> String {
        var parts = [e.date.formatted(date: .omitted, time: .shortened)]
        if e.pages > 0 { parts.append(e.pages.of("page")) }
        if e.seconds >= 60 { parts.append("\(e.seconds / 60) min\(e.isAudio ? " listened" : "")") }
        return parts.joined(separator: ", ")
    }
}
