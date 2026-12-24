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
    @Query(ReadingEntry.withBooks) private var entries: [ReadingEntry]
    @Query private var books: [Book]

    private func section(_ title: String, _ kinds: [Companion.Kind], _ open: Set<Companion>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 18) {
                ForEach(Companion.allCases.filter { kinds.contains($0.kind) }) { tile($0, unlocked: open.contains($0)) }
            }
        }
    }

    var body: some View {
        let stats = Stats(entries: entries.map(\.info), settings: settings.value)
        let open = settings.value.earned(stats, books: books)
        VStack(alignment: .leading, spacing: 28) {
            section("Creatures", [.creature], open)
            section("Books", [.stack, .object], open)
            section("Scenes", [.scene], open)
        }
        .onAppear { settings.value.keepEarned(stats, books: books) }
    }

    private func sample(_ c: Companion) -> [FillLayer] {
        let colors = CoverColor.allCases
        let i = Companion.allCases.firstIndex(of: c) ?? 0
        return [FillLayer(id: "a", color: colors[(i + 1) % colors.count], top: 0.48),
                FillLayer(id: "b", color: colors[i % colors.count], top: 1)]
    }

    private func tile(_ c: Companion, unlocked: Bool) -> some View {
        let selected = settings.value.companion == c
        return Button {
            settings.value.companion = c
            settings.value.dayCompanions[Stats.dayKey(Date(), .current)] = c.rawValue
            onPick()
        } label: {
            VStack(spacing: 6) {
                CompanionView(companion: c, layers: unlocked ? sample(c) : [],
                              detail: unlocked ? .full : .none, base: unlocked ? nil : Color(.systemGray4))
                    .frame(height: 104)
                    .clipShape(.rect(cornerRadius: c.kind == .scene ? 16 : 0))
                Text(c.title).font(.subheadline.bold())
                Text(unlocked ? (selected ? "Chosen" : "Ready") : c.unlockHint)
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 176, alignment: .top)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 22))
            .overlay { if selected { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.accentColor, lineWidth: 3) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title), \(unlocked ? "ready" : "locked. \(c.unlockHint)")")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("companion-\(c.rawValue)")
    }
}

extension ReadingSettings {
    func earned(_ stats: Stats, books: [Book]) -> Set<Companion> {
        let full = stats.fullDays(), streak = stats.longestStreak(today: Date())
        let done = books.filter { $0.status == .finished }.count
        return Set(Companion.allCases.filter {
            unlocked.contains($0.rawValue) || $0.isUnlocked(fullDays: full, longestStreak: streak, books: done)
        })
    }

    /// Once earned, a picture stays earned even if goals change later.
    mutating func keepEarned(_ stats: Stats, books: [Book]) {
        unlocked.formUnion(earned(stats, books: books).map(\.rawValue))
    }
}
