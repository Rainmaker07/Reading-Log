import SwiftUI
import SwiftData

struct GoalsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Query(ReadingEntry.withBooks) private var entries: [ReadingEntry]
    @Query(sort: \Book.addedAt) private var books: [Book]
    @State private var showEdit = false
    @State private var editing: Book?

    private let calendar = Calendar.current

    var body: some View {
        let now = Date()
        let stats = Stats(entries: entries.map(\.info), settings: settings.value)
        let done = books.finished(inYearOf: now, calendar: calendar)
        let dated = books.filter { $0.status == .reading && $0.targetDate != nil }
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    yearCard(done, now)
                    ForEach(dated) { book in
                        Button { editing = book } label: { targetCard(book, now) }.buttonStyle(.plain)
                    }
                    dailyCard(stats, now)
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Goals")
            .toolbar { Button("Edit goals", systemImage: "slider.horizontal.3") {
                // Raising a goal must not take away pictures already earned.
                settings.value.keepEarned(stats, books: books)
                showEdit = true
            } }
            .sheet(isPresented: $showEdit) { GoalEditor().closesForSession() }
            .sheet(item: $editing) { BookEditor(book: $0).closesForSession() }
        }
    }

    private func yearCard(_ done: [Book], _ now: Date) -> some View {
        let pace = Stats.pace(finished: done.count, goal: settings.value.yearGoal, today: now, calendar: calendar)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Books in \(now.formatted(.dateTime.year()))").font(.headline)
                    Text("\(done.count) of \(settings.value.yearGoal)").font(.system(size: 44, weight: .heavy, design: .rounded))
                }
                Spacer()
                Text(done.count >= settings.value.yearGoal ? "Goal met" : pace > 0 ? "\(pace) ahead" : pace == 0 ? "On pace" : "\(-pace) behind")
                    .font(.subheadline.bold()).padding(.horizontal, 13).padding(.vertical, 8)
                    .background(.white.opacity(0.55), in: .capsule)
            }
            .padding(.horizontal, 20).padding(.top, 18)
            ShelfView(colors: done.map(\.color), goal: settings.value.yearGoal)
        }
        .foregroundStyle(Color.ink)
        .background(Color.sun)
        .clipShape(.rect(cornerRadius: 30))
    }

    private func targetCard(_ book: Book, _ now: Date) -> some View {
        let target = book.targetDate ?? now
        let late = calendar.startOfDay(for: target) < calendar.startOfDay(for: now)
        let need = Stats.pagesPerDay(left: book.pagesLeft, until: target, today: now, calendar: calendar)
        let daily = book.isAudio
            ? Stats.pagesPerDay(left: book.minutesLeft, until: target, today: now, calendar: calendar).of("minute") + " of listening a day"
            : need.of("page") + " a day"
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Finish \(book.title) by \(target.formatted(.dateTime.day().month(.wide)))").font(.headline)
                Text(late ? "The date has passed. Tap to pick a new one." : "\(daily) gets you there")
                    .font(.subheadline).foregroundStyle(.secondary)
                TrailView(progress: book.progress, color: book.color.color)
                    .frame(height: 58)
                    .accessibilityElement()
                    .accessibilityLabel(book.placeText)
            }
        }
    }

    private func dailyCard(_ stats: Stats, _ now: Date) -> some View {
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Every day").font(.headline)
                    Text("\(settings.value.dailyGoal) \(settings.value.unit.title.lowercased())")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                    Text("\(stats.streak(today: now).of("day")) in a row, best \(stats.longestStreak(today: now))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                CompanionView(companion: settings.value.companion, layers: stats.layers(on: now), detail: .glasses,
                              base: Color(.systemGray5))
                    .frame(width: 90, height: 96)
                    .clipShape(.rect(cornerRadius: settings.value.companion.kind == .scene ? 14 : 0))
            }
        }
    }
}

/// A winding path to the last page.
struct TrailView: View {
    var progress: Double
    var color: Color

    private func trail(_ size: CGSize) -> Path {
        SVGPath.parse("M10 48C60 48 60 14 112 16S180 52 226 44S270 14 300 14")
            .applying(CGAffineTransform(scaleX: size.width / 322, y: size.height / 60))
    }

    var body: some View {
        GeometryReader { geo in
            let path = trail(geo.size)
            let point = path.trimmedPath(from: 0, to: max(0.001, progress)).currentPoint ?? .zero
            ZStack(alignment: .topLeading) {
                path.stroke(Color(.systemGray5), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                path.trimmedPath(from: 0, to: progress).stroke(color, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                Image(systemName: "flag.fill").font(.title3)
                    .position(x: geo.size.width * 306 / 322, y: 4)
                Circle().fill(.white).stroke(color, lineWidth: 5).frame(width: 20, height: 20).position(point)
            }
        }
    }
}

struct GoalEditor: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let today = Stats.dayKey(Date(), .current)
        NavigationStack {
            Form {
                Section("Every day") {
                    Picker("Count", selection: $settings.value.unit) {
                        ForEach(GoalUnit.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if settings.value.unit == .pages {
                        Stepper("\(settings.value.pagesGoal) pages", value: $settings.value.pagesGoal, in: 5...500, step: 5)
                        Toggle("Count listening (2 min = 1 page)", isOn: $settings.value.countListening)
                    } else {
                        Stepper("\(settings.value.minutesGoal) minutes", value: $settings.value.minutesGoal, in: 5...600, step: 5)
                    }
                }
                Section("This year") {
                    Stepper(settings.value.yearGoal.of("book"), value: $settings.value.yearGoal, in: 1...200)
                }
                Section {
                    HStack {
                        ForEach(orderedWeekdays, id: \.self) { day in
                            let on = settings.value.restWeekdays.contains(day)
                            Button {
                                if on { settings.value.restWeekdays.remove(day) } else { settings.value.restWeekdays.insert(day) }
                            } label: {
                                Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                                    .font(.headline)
                                    .foregroundStyle(on ? Color.white : Color.primary)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(on ? Color.accentColor : Color(.tertiarySystemFill), in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Calendar.current.standaloneWeekdaySymbols[day - 1])
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Toggle("Rest today", isOn: Binding(
                        get: { settings.value.restDays.contains(today) },
                        set: { if $0 { settings.value.restDays.insert(today) } else { settings.value.restDays.remove(today) } }))
                } header: { Text("Rest days") } footer: { Text("Skipping a rest day never breaks your streak.") }
            }
            .navigationTitle("Edit goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
    }

    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }
}
