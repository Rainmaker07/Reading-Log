import SwiftUI
import SwiftData

struct GoalsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var now
    @Query(sort: \Book.addedAt) private var books: [Book]
    @State private var showEdit = false
    @State private var showChallenges = false
    @State private var editing: Book?
    @State private var showTour = false

    private let calendar = Calendar.current

    var body: some View {
        let done = books.finished(inYearOf: now, calendar: calendar)
        let dated = books.filter { $0.status == .reading && $0.targetDate != nil }
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    yearCard(done)
                    ForEach(dated) { book in
                        Button { editing = book } label: { targetCard(book) }.buttonStyle(.plain)
                    }
                    dailyCard
                    challengesCard
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Goals")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("How it works", systemImage: "questionmark") { showTour = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit goals", systemImage: "slider.horizontal.3") {
                        // Raising a goal must not take away pictures already earned.
                        settings.value.keepEarned(stats, books: books)
                        showEdit = true
                    }
                }
            }
            .fullScreenCover(isPresented: $showTour) {
                TourView(isReplay: true) { _ in showTour = false }.closesForSession()
            }
            .sheet(isPresented: $showEdit) { GoalEditor().closesForSession() }
            .sheet(isPresented: $showChallenges) { ChallengesView().closesForSession() }
            .sheet(item: $editing) { BookPage(book: $0).closesForSession() }
        }
    }

    private func yearCard(_ done: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Books in \(now.formatted(.dateTime.year()))").font(.headline)
                    Spacer()
                    Text(Stats.paceMessage(finished: done.count, goal: settings.value.yearGoal, today: now, calendar: calendar))
                        .font(.subheadline.bold()).lineLimit(1).padding(.horizontal, 13).padding(.vertical, 8)
                        .background(.white.opacity(0.55), in: .capsule)
                }
                Text("\(done.count) of \(settings.value.yearGoal)").font(.system(size: 44, weight: .heavy, design: .rounded))
            }
            .padding(.horizontal, 20).padding(.top, 18)
            ShelfView(colors: done.map(\.color), goal: settings.value.yearGoal)
        }
        .foregroundStyle(Color.ink)
        .background(Color.sun)
        .clipShape(.rect(cornerRadius: 30))
    }

    private var challengesCard: some View {
        let infos = books.map { BookInfo($0) }
        let open = settings.value.challenges.map { ($0, $0.progress(stats, books: infos)) }.filter { $0.0.isOpen($0.1, today: now) }
        return Button { showChallenges = true } label: {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Challenges").font(.headline)
                        Spacer()
                        Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(.secondary)
                    }
                    if open.isEmpty {
                        HStack(spacing: 14) {
                            IconArt(layers: Icons.mug, fraction: 0.6, tint: CoverColor.blue.color).frame(width: 64, height: 64)
                                .environment(\.colorScheme, .light)
                            Text("Short goals with a badge at the end. Start one.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(open.prefix(2), id: \.0.id) { ChallengeRow(challenge: $0.0, progress: $0.1) }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("challenges")
    }

    private func targetCard(_ book: Book) -> some View {
        let target = book.targetDate ?? now
        let late = calendar.startOfDay(for: target) < calendar.startOfDay(for: now)
        let need = Stats.pagesPerDay(left: book.pagesLeft, until: target, today: now, calendar: calendar)
        let daily = book.isAudio
            ? Stats.pagesPerDay(left: book.minutesLeft, until: target, today: now, calendar: calendar).of("minute") + " of listening a day"
            : need.of("page") + " a day"
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Finish \(book.title) by \(target.formatted(.dateTime.day().month(.wide)))").font(.headline)
                Text(late ? "The date has passed. Edit the book to pick a new one." : "\(daily) gets you there")
                    .font(.subheadline).foregroundStyle(.secondary)
                TrailView(progress: book.progress, color: book.color.color)
                    .frame(height: 58)
                    .accessibilityElement()
                    .accessibilityLabel(book.placeText)
            }
        }
    }

    private var dailyCard: some View {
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
    @Environment(\.openURL) private var openURL
    @Environment(\.today) private var now
    @State private var isBlocked = false

    private var today: String { Stats.dayKey(now, .current) }

    /// Days that have been keep the goal they had.
    private func goal<Value>(_ path: WritableKeyPath<ReadingSettings, Value>) -> Binding<Value> {
        Binding(get: { settings.value[keyPath: path] },
                set: { new in settings.value.changeGoal(from: today) { $0[keyPath: path] = new } })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Count", selection: goal(\.unit)) {
                        ForEach(GoalUnit.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if settings.value.unit == .pages {
                        Stepper("\(settings.value.pagesGoal) pages", value: goal(\.pagesGoal), in: 5...500, step: 5)
                        Toggle("Count listening (2 min = 1 page)", isOn: goal(\.countListening))
                    } else {
                        Stepper("\(settings.value.minutesGoal) minutes", value: goal(\.minutesGoal), in: 5...600, step: 5)
                    }
                    NavigationLink("Quick buttons") { QuickButtonsEditor() }
                } header: { Text("Every day") } footer: { Text("A new goal starts today. Earlier days keep theirs.") }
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
                Section {
                    Toggle("Daily reminder", isOn: Binding(get: { settings.value.reminder != nil }, set: setReminder))
                    if settings.value.reminder != nil {
                        DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                } footer: { Text("Only on days you haven't read yet, and never on a rest day.") }
            }
            .alert("Notifications are off for Reading Log", isPresented: $isBlocked) {
                Button("Open Settings") { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Allow them in Settings to get a reminder.") }
            .navigationTitle("Edit goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
    }

    private func setReminder(_ isOn: Bool) {
        settings.value.reminder = isOn ? 20 * 60 + 30 : nil
        guard isOn, !Demo.isOn else { return }
        Task {
            guard await !Reminders.allow() else { return Reminders.update() }
            settings.value.reminder = nil
            isBlocked = true
        }
    }

    private var reminderTime: Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: {
                let minute = settings.value.reminder ?? 0
                return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now) ?? now
            },
            set: { settings.value.reminder = calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0) })
    }

    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }
}

/// The three amounts next to Undo on the Today screen.
private struct QuickButtonsEditor: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        Form {
            Section("Pages") { steppers(\.quickPages, "page") }
            Section {
                steppers(\.quickMinutes, "minute")
            } header: { Text("Minutes") } footer: { Text("Used for audiobooks, and for every book when your goal is in minutes.") }
        }
        .navigationTitle("Quick buttons")
    }

    private func steppers(_ path: WritableKeyPath<ReadingSettings, [Int]>, _ noun: String) -> some View {
        ForEach(settings.value[keyPath: path].indices, id: \.self) { i in
            let amount = settings.value[keyPath: path][i]
            Stepper("+" + amount.of(noun), value: Binding(get: { amount }, set: { settings.value[keyPath: path][i] = $0 }),
                    in: 1...200)
        }
    }
}
