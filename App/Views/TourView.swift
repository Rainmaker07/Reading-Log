import SwiftUI
import SwiftData

/// Something big enough to tell people about after an update. A new feature of that
/// size gets a line here, with the number one higher than the last.
struct News {
    let version: Int
    let symbol: String
    let color: CoverColor
    let title: String
    let text: String

    static let all: [News] = [
        News(version: 5, symbol: "percent", color: .blue, title: "Page or percent, per book", text: "Each book remembers how you log it"),
        News(version: 4, symbol: "pawprint.fill", color: .teal, title: "Ten new animals", text: "Earned by how you read. See Pictures"),
        News(version: 3, symbol: "bookmark.slash.fill", color: .plum, title: "Didn't finish", text: "A shelf for books you gave up on"),
        News(version: 3, symbol: "star.leadinghalf.filled", color: .amber, title: "Half stars", text: "Tap a star twice for a half"),
        News(version: 2, symbol: "books.vertical.fill", color: .plum, title: "Switch books by cover", text: "The arrows beside your book on Today"),
        News(version: 1, symbol: "party.popper.fill", color: .tomato, title: "Cheer and nudge animations", text: "See your friend's animal jump"),
        News(version: 1, symbol: "headphones", color: .ink, title: "Audiobook symbols", text: "See who is listening"),
        News(version: 1, symbol: "photo.fill", color: .teal, title: "Covers in Together", text: "Real covers in the feed"),
    ]

    static var latest: Int { all.map(\.version).max() ?? 0 }
}

/// Shown once: what the app can do, and the few things worth setting up at the start.
struct TourView: View {
    /// Opened again from the app, rather than on the first start.
    var isReplay = false
    /// True to go on to adding a first book.
    let done: (_ addBook: Bool) -> Void

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.today) private var today
    @Environment(\.openURL) private var openURL
    @Query private var books: [Book]
    @State private var page = 0
    @State private var isBlocked = false

    private static let grounds: [(Color, Color)] = [
        (.sun, Pastel.sunLow), (Pastel.rose, Pastel.roseLow), (Color(hex: 0xCFE6C4), Color(hex: 0xBBD9AE)),
        (Color(hex: 0xBCD8F6), Color(hex: 0xA6C9F0)), (Pastel.lilac, Pastel.lilacLow), (.sun, Pastel.sunLow),
        (Color(hex: 0xCFE6C4), Color(hex: 0xBBD9AE)),
    ]

    private var last: Int { Self.grounds.count - 1 }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Spacer()
                Button("Skip") { done(false) }.font(.subheadline.bold()).opacity(page == last ? 0 : 1).disabled(page == last)
            }
            .padding(.horizontal, 22)
            TabView(selection: $page) {
                ForEach(Self.grounds.indices, id: \.self) { i in
                    // Scrolls on a small phone or with large text.
                    GeometryReader { geo in
                        ScrollView {
                            content(i).padding(.horizontal, 22).frame(maxWidth: .infinity, minHeight: geo.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            dots
            Button {
                if page == last { done(books.isEmpty && !isReplay) } else { withAnimation { page += 1 } }
            } label: {
                Text(page == 0 ? "Get started" : page < last ? "Next" : isReplay ? "Done" : books.isEmpty ? "Add my first book" : "Start reading")
                    .font(.headline).frame(maxWidth: .infinity)
            }
            .inkButton().controlSize(.large)
            .padding(.horizontal, 22).padding(.bottom, 10)
        }
        .foregroundStyle(Color.ink)
        .pastel(Self.grounds[page].0, Self.grounds[page].1)
        .animation(.easeInOut, value: page)
        .alert("Notifications are off for Reading Log", isPresented: $isBlocked) {
            Button("Open Settings") { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Allow them in Settings to get a reminder.") }
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(Self.grounds.indices, id: \.self) { i in
                Capsule().fill(Color.ink.opacity(i == page ? 1 : 0.25)).frame(width: i == page ? 20 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Page \(page + 1) of \(Self.grounds.count)")
    }

    @ViewBuilder private func content(_ i: Int) -> some View {
        switch i {
        case 0: welcome
        case 1: setUp
        case 2: library
        case 3: logging
        case 4: goals
        case 5: together
        default: ready
        }
    }

    // MARK: Pages

    private func layout<Art: View>(_ title: String, _ text: String, tags: [(String, String)] = [], @ViewBuilder art: () -> Art) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.largeTitle.weight(.heavy)).accessibilityAddTraits(.isHeader)
            Text(text).font(.subheadline.weight(.medium))
            Spacer(minLength: 8)
            VStack(spacing: 12) { art() }.frame(maxWidth: .infinity)
            Spacer(minLength: 8)
            if !tags.isEmpty { TagRow(tags: tags) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var welcome: some View {
        layout("Welcome to Reading Log", "Your buddy fills with colour as you read.") {
            buddy(settings.value.companion, [(.teal, 0.26), (.tomato, 0.5)], book: .tomato, height: 250)
        }
    }

    private var setUp: some View {
        let unit = settings.value.unit
        return layout("Make it yours", "You can change all of this later.") {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(creatures, id: \.rawValue) { creature in choice(creature) }
                }
                .padding(2)
            }
            .scrollIndicators(.hidden)
            VStack(spacing: 8) {
                Text("Daily goal").font(.footnote.bold())
                Picker("Count in", selection: Binding(get: { unit }, set: { new in changeGoal { $0.unit = new } })) {
                    ForEach(GoalUnit.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    step("Less", "minus", by: -5)
                    Spacer()
                    VStack(spacing: 0) {
                        Text("\(settings.value.dailyGoal)").font(.system(size: 46, weight: .heavy)).monospacedDigit()
                        Text(unit == .pages ? "pages" : "minutes").font(.footnote.bold())
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    step("More", "plus", by: 5)
                }
            }
            .panel()
            Toggle(isOn: Binding(get: { settings.value.reminder != nil }, set: setReminder)) {
                Label("Evening reminder", systemImage: "bell").font(.subheadline.bold())
            }
            .tint(.green)
            .panel()
        }
    }

    private var library: some View {
        layout("Build your library", "Search, import your history or add by hand.",
               tags: [("magnifyingglass", "Search by title or ISBN"), ("globe", "Your language"), ("square.and.arrow.down", "Goodreads"), ("square.and.arrow.down", "StoryGraph"), ("headphones", "Audiobooks"), ("photo", "Pick a cover"), ("calendar.badge.clock", "Target date")]) {
            Label("Title, author or ISBN", systemImage: "magnifyingglass").font(.subheadline).foregroundStyle(Color.gray).panel()
            HStack(spacing: -8) {
                cover("Emma", "Jane Austen", .tomato, width: 92).rotationEffect(.degrees(-7))
                cover("The Moonstone", "Wilkie Collins", .teal, width: 104).zIndex(1)
                cover("North and South", "Elizabeth Gaskell", .plum, width: 92).rotationEffect(.degrees(7))
            }
        }
    }

    private var logging: some View {
        layout("Log it your way", "Every page or minute colours your buddy.",
               tags: [("timer", "Lock Screen timer"), ("percent", "Pages, minutes or %"), ("square.grid.2x2", "Widgets"), ("arrow.uturn.backward", "Quick buttons and undo"), ("star", "Half stars and quotes"), ("bookmark.slash", "Didn't finish shelf"), ("bell", "Daily reminder")]) {
            buddy(.bear, [(.blue, 0.28), (.amber, 0.55)], book: .plum, height: 150)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("32").font(.system(size: 48, weight: .heavy))
                Text("of 50 pages").font(.footnote.bold())
            }
            HStack(spacing: 8) {
                ForEach(["+1", "+5", "+10"], id: \.self) { amount in
                    Text(amount).font(.subheadline.bold()).frame(width: 52, height: 40).background(.white.opacity(0.6), in: .capsule)
                }
                Image(systemName: "timer").foregroundStyle(.white).frame(width: 52, height: 40).background(Color.ink, in: .capsule)
            }
        }
    }

    private var goals: some View {
        let shelf: [CoverColor] = [.plum, .amber, .green, .pink, .blue, .ink, .tomato, .teal]
        return layout("Watch it grow", "Goals, streaks and a year on your shelf.",
                      tags: [("flame", "Streaks and savers"), ("moon", "Rest days"), ("calendar", "Journey"), ("flag", "Challenges"), ("medal", "Badges"), ("gift", "Wrapped"), ("pawprint", "New pictures"), ("externaldrive", "Backup")]) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Books this year").font(.caption.bold())
                Text("8 of 12").font(.title.weight(.heavy))
                ShelfView(colors: shelf, goal: 12)
            }
            .padding(16)
            .background(Color.sun, in: .rect(cornerRadius: 24))
            HStack(spacing: 14) {
                badge("flame.fill", .tomato)
                badge("medal.fill", .amber)
                badge("book.fill", .teal)
                badge("gift.fill", .plum)
            }
        }
    }

    private var together: some View {
        layout("Read together", "With your partner or friends, on iPhone or Android.",
               tags: [("envelope", "Private code"), ("bubble.left", "Feed and reactions"), ("photo", "Covers"), ("headphones", "Audiobook symbols"), ("party.popper", "Cheers and nudges"), ("target", "Weekly goal"), ("person.2", "Reading room"), ("book", "Buddy reads"), ("hand.thumbsup", "Recommendations"), ("pawprint", "New animals")]) {
            HStack(spacing: 30) {
                reader("You", "32", settings.value.companion, .tomato)
                reader("Friend", "41", .bear, .teal)
            }
            HStack(spacing: 10) {
                ForEach(["👏 Cheer", "📚 Nudge"], id: \.self) { text in
                    Text(text).font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44).background(.white.opacity(0.6), in: .capsule)
                }
            }
        }
    }

    private var ready: some View {
        layout("You're ready!", "Back up your log any time under Library.") {
            buddy(settings.value.companion, [(.teal, 0.4), (.tomato, 1)], book: nil, height: 250)
        }
    }

    // MARK: Parts

    private var creatures: [Companion] {
        Companion.allCases.filter {
            $0.kind == .creature
                && (settings.value.unlocked.contains($0.rawValue) || $0.isUnlocked(fullDays: 0, longestStreak: 0, books: 0))
        }
    }

    private func buddy(_ companion: Companion, _ fill: [(CoverColor, Double)], book: CoverColor?, height: CGFloat) -> some View {
        let layers: [FillLayer] = fill.enumerated().map { FillLayer(id: "\($0.offset)", color: $0.element.0, top: $0.element.1) }
        return CompanionView(companion: companion, layers: layers, detail: .full, book: book, base: Color(hex: 0xFFF6DD))
            .frame(width: height * 0.9, height: height)
    }

    private func choice(_ creature: Companion) -> some View {
        let isChosen = settings.value.companion == creature
        return Button {
            settings.value.companion = creature
            settings.value.dayCompanions[Stats.dayKey(today, .current)] = creature.rawValue
        } label: {
            buddy(creature, [(.tomato, 1)], book: nil, height: 70)
                .padding(.vertical, 8).frame(width: 84)
                .background(.white, in: .rect(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).stroke(isChosen ? Color.ink : .clear, lineWidth: 3) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(creature.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func step(_ label: String, _ symbol: String, by amount: Int) -> some View {
        Button(label, systemImage: symbol) {
            changeGoal {
                if $0.unit == .pages { $0.pagesGoal = min(500, max(5, $0.pagesGoal + amount)) }
                else { $0.minutesGoal = min(600, max(5, $0.minutesGoal + amount)) }
            }
        }
        .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
    }

    private func changeGoal(_ change: (inout ReadingSettings) -> Void) {
        settings.value.changeGoal(from: Stats.dayKey(today, .current), change)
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

    private func cover(_ title: String, _ author: String, _ color: CoverColor, width: CGFloat) -> some View {
        CoverView(title: title, author: author, color: color, data: nil, width: width)
    }

    private func badge(_ symbol: String, _ color: CoverColor) -> some View {
        Image(systemName: symbol).font(.title2).foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(color.color, in: .circle)
            .overlay { Circle().stroke(.white, lineWidth: 3) }
            .accessibilityHidden(true)
    }

    private func reader(_ name: String, _ total: String, _ companion: Companion, _ color: CoverColor) -> some View {
        VStack(spacing: 2) {
            buddy(companion, [(color, 0.6)], book: color, height: 120)
            Text(total).font(.system(size: 34, weight: .heavy))
            Text(name).font(.footnote.bold())
        }
        .accessibilityElement(children: .combine)
    }
}

/// Small labels that wrap onto as many lines as they need.
private struct TagRow: View {
    let tags: [(String, String)]

    var body: some View {
        WrappingRows(spacing: 6) {
            ForEach(tags.indices, id: \.self) { i in
                Label(tags[i].1, systemImage: tags[i].0).font(.caption.bold()).lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(.white.opacity(0.6), in: .capsule)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Lays things out in centred rows, starting a new one when the next doesn't fit.
private struct WrappingRows: Layout {
    var spacing: CGFloat

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var used: CGFloat = 0
        for (i, view) in subviews.enumerated() {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if !rows[rows.count - 1].isEmpty, used + size.width > width { rows.append([]); used = 0 }
            rows[rows.count - 1].append((i, size))
            used += size.width + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let heights: [CGFloat] = rows(subviews, width: width).map { row in row.map(\.size.height).max() ?? 0 }
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            let taken: CGFloat = row.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(0, row.count - 1))
            var x = bounds.minX + (bounds.width - taken) / 2
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += (row.map(\.size.height).max() ?? 0) + spacing
        }
    }
}

/// What has arrived since this phone last looked.
struct NewsView: View {
    let since: Int
    let done: () -> Void
    @EnvironmentObject private var settings: SettingsStore

    /// Everything, if there is nothing newer than what was seen.
    private var items: [News] {
        let new = News.all.filter { $0.version > since }
        return new.isEmpty ? News.all : new
    }

    var body: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("New in Reading Log").font(.largeTitle.weight(.heavy)).padding(.top, 20)
                    CompanionView(companion: settings.value.companion, layers: [FillLayer(id: "a", color: .teal, top: 1)],
                                  detail: .full, base: Color(hex: 0xFFF6DD))
                        .frame(width: 110, height: 120).frame(maxWidth: .infinity)
                    ForEach(items, id: \.title) { item in
                        HStack(spacing: 14) {
                            Image(systemName: item.symbol).foregroundStyle(.white)
                                .frame(width: 44, height: 44).background(item.color.color, in: .circle)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.subheadline.bold())
                                Text(item.text).font(.footnote)
                            }
                        }
                        .panel(padding: 12)
                    }
                }
                .padding(.horizontal, 22)
            }
            Button(action: done) { Text("Got it").font(.headline).frame(maxWidth: .infinity) }
                .inkButton().controlSize(.large)
                .padding(.horizontal, 22).padding(.bottom, 10)
        }
        .foregroundStyle(Color.ink)
        .pastel(.sun, Pastel.sunLow)
    }
}
