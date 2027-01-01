import SwiftUI
import SwiftData

struct CompanionGallery: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView { CompanionGrid { dismiss() }.padding(20) }
                .navigationTitle("Pictures")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
        }
    }
}

struct CompanionGrid: View {
    var onPick: () -> Void = {}

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Query private var books: [Book]
    @Query private var entries: [ReadingEntry]
    @State private var feats: [Companion: Int] = [:]

    /// Worked out once, not again for every picture.
    @State private var earnedSoFar = (fullDays: 0, streak: 0, books: 0)

    private enum Earning { case usual, together, feats }

    private func section(_ title: String, _ kinds: [Companion.Kind], _ open: Set<Companion>, _ earning: Earning = .usual) -> some View {
        let pictures = Companion.allCases.filter { picture in
            let how: Earning = picture.isFeat ? .feats : picture.isForTogether ? .together : .usual
            return kinds.contains(picture.kind) && how == earning
        }
        return Section {
            ForEach(pictures) { tile($0, unlocked: open.contains($0)) }
        } header: {
            Text(title).font(.title3.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, title == "Creatures" ? 0 : 10)
                .padding(.bottom, -6)
        }
    }

    var body: some View {
        let open = settings.value.earned(stats, books: books, feats: feats)
        // One grid for every section: a grid each, stacked up, guesses their heights and jumps while scrolling.
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 18) {
            section("Creatures", [.creature], open)
            section("From challenges", [.creature], open, .feats)
            section("From reading together", [.creature], open, .together)
            section("Books", [.stack, .object], open)
            section("Scenes", [.scene], open)
        }
        .onAppear {
            feats = settings.value.featProgress(entries, books)
            settings.value.keepEarned(stats, books: books, feats: feats)
            earnedSoFar = (stats.fullDays(), stats.longestStreak(today: today), books.finishedHere())
        }
    }

    private func sample(_ c: Companion) -> [FillLayer] {
        let colors = CoverColor.allCases
        let i = Companion.allCases.firstIndex(of: c) ?? 0
        return [FillLayer(id: "a", color: colors[(i + 1) % colors.count], top: 0.48),
                FillLayer(id: "b", color: colors[i % colors.count], top: 1)]
    }

    private func tile(_ c: Companion, unlocked: Bool) -> some View {
        let selected = settings.value.companion == c
        let progress = unlocked ? nil : c.progress(fullDays: earnedSoFar.fullDays, longestStreak: earnedSoFar.streak, books: earnedSoFar.books, feats: feats)
        return Button {
            settings.value.companion = c
            settings.value.dayCompanions[Stats.dayKey(today, .current)] = c.rawValue
            onPick()
        } label: {
            VStack(spacing: 6) {
                // The Together animals are shown off in their own colours.
                CompanionView(companion: c, layers: unlocked && c.coat == nil ? sample(c) : [],
                              detail: unlocked ? .full : .none,
                              base: unlocked ? c.coat.map { Color(hex: $0) } : Color(.systemGray4))
                    .frame(height: 104)
                    .clipShape(.rect(cornerRadius: c.kind == .scene ? 16 : 0))
                // Two lines, so that a long name is shown whole.
                Text(c.title).font(.subheadline.bold()).multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                // Every tile keeps room for the longest hint and for progress, so that all are the same size.
                Text(unlocked ? (selected ? "Chosen" : "Ready") : c.unlockHint)
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .lineLimit(3, reservesSpace: true).minimumScaleFactor(0.8)
                VStack(spacing: 6) {
                    ProgressLine(value: progress.map { Double($0.done) / Double($0.goal) } ?? 0, color: .accentColor).padding(.horizontal, 8)
                    Text(progress?.text ?? " ").font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .opacity(progress == nil ? 0 : 1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .top)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 22))
            .overlay { if selected { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.accentColor, lineWidth: 3) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title), \(unlocked ? "ready" : "locked. \(c.unlockHint)")" + (progress.map { ", " + $0.text } ?? ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("companion-\(c.rawValue)")
    }
}

extension ReadingSettings {
    func featProgress(_ entries: [ReadingEntry], _ books: [Book]) -> [Companion: Int] {
        Feats.done(
            entries.map { Feats.Reading(date: $0.date, addedAt: $0.addedAt, seconds: $0.seconds, isAudio: $0.isAudio,
                                        isQuote: $0.isQuote, isReading: $0.isReading, bookID: $0.book?.id) },
            books.map { Feats.Title(id: $0.id, genre: $0.genre, finishes: $0.finishes) },
            since: featsSince ?? Date(), stopped: stoppedBooks)
    }

    func earned(_ stats: Stats, books: [Book], feats: [Companion: Int] = [:]) -> Set<Companion> {
        let full = stats.fullDays(), streak = stats.longestStreak(today: Date())
        let done = books.finishedHere()
        return Set(Companion.allCases.filter {
            unlocked.contains($0.rawValue) || $0.isUnlocked(fullDays: full, longestStreak: streak, books: done)
        }).union(Feats.earned(feats))
    }

    /// Once earned, a picture stays earned even if goals change later.
    mutating func keepEarned(_ stats: Stats, books: [Book], feats: [Companion: Int] = [:]) {
        unlocked.formUnion(earned(stats, books: books, feats: feats).map(\.rawValue))
    }
}
