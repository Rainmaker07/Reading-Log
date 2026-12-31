import SwiftUI
import SwiftData

/// One challenge, with its picture filling as you go.
struct ChallengeRow: View {
    let challenge: Challenge
    let progress: Challenge.Progress

    var body: some View {
        HStack(spacing: 12) {
            IconArt(layers: challenge.picture, fraction: progress.fraction, tint: challenge.color.color)
                .frame(width: 84, height: 84)
                .environment(\.colorScheme, .light)
            VStack(alignment: .leading, spacing: 4) {
                Text(challenge.name).font(.headline)
                Text(challenge.summary).font(.footnote.weight(.medium))
                Text(challenge.count(progress)).font(.system(.title3, design: .rounded, weight: .heavy))
                ProgressLine(value: progress.fraction, color: challenge.color.color)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(challenge.color.color.opacity(0.16), in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

extension Challenge {
    var ends: String {
        guard let day = Stats.day(to, .current) else { return "" }
        return "Ends \(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
    }
}

struct ChallengesView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Environment(\.dismiss) private var dismiss
    @Query private var books: [Book]
    @State private var showNew = false
    @State private var showBadges = false
    @State private var givingUp: Challenge?

    var body: some View {
        let infos = books.map { BookInfo($0) }
        let open = settings.value.challenges.map { ($0, $0.progress(stats, books: infos)) }
            .filter { $0.0.isOpen($0.1, today: today) }
        let ready = Challenge.presets(today: today).filter { preset in !open.contains { $0.0.name == preset.name } }
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(open, id: \.0.id) { challenge, progress in
                        ChallengeRow(challenge: challenge, progress: progress)
                            .overlay(alignment: .topTrailing) {
                                Menu {
                                    Text(challenge.ends)
                                    Button("Give up", systemImage: "trash", role: .destructive) { givingUp = challenge }
                                } label: {
                                    Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 40).contentShape(.rect)
                                }
                                .accessibilityLabel("About \(challenge.name)")
                            }
                    }
                    if !ready.isEmpty {
                        Text("Start one").font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(ready, id: \.name) { preset in
                            Button { settings.value.challenges.append(preset) } label: { presetRow(preset) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("preset-\(preset.name)")
                        }
                    }
                    Button("Make your own", systemImage: "plus") { showNew = true }.buttonStyle(.glassProminent).controlSize(.large)
                    Button("Badge shelf", systemImage: "rosette") { showBadges = true }.buttonStyle(.glass).controlSize(.large)
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Challenges")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
            .confirmationDialog("Give up \(givingUp?.name ?? "this challenge")?",
                                isPresented: Binding(get: { givingUp != nil }, set: { if !$0 { givingUp = nil } }),
                                titleVisibility: .visible, presenting: givingUp) { challenge in
                Button("Give up", role: .destructive) { settings.value.challenges.removeAll { $0.id == challenge.id } }
            }
            .sheet(isPresented: $showNew) { NewChallengeView().closesForSession() }
            .sheet(isPresented: $showBadges) { BadgeShelf().closesForSession() }
        }
    }

    private func presetRow(_ preset: Challenge) -> some View {
        Card {
            HStack(spacing: 14) {
                IconArt(layers: preset.picture, fraction: 0, tint: preset.color.color).frame(width: 52, height: 52)
                    .environment(\.colorScheme, .light)
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name).font(.headline)
                    Text("\(preset.summary). \(preset.ends).").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Color.accentColor)
            }
        }
    }
}

struct NewChallengeView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.today) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var kind = Challenge.Kind.pages
    @State private var genre = Genre.mystery
    @State private var amounts: [Challenge.Kind: Int] = [.pages: 250, .minutes: 300, .books: 3, .genre: 2]
    @State private var until = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()

    private var amount: Int { amounts[kind] ?? 1 }
    private var name: String {
        switch kind {
        case .pages: amount.of("page")
        case .minutes: amount.of("minute")
        case .books: amount.of("book")
        default: "\(genre.title) month"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Count", selection: $kind) {
                        Text("Pages").tag(Challenge.Kind.pages)
                        Text("Minutes").tag(Challenge.Kind.minutes)
                        Text("Books").tag(Challenge.Kind.books)
                        Text("Genre").tag(Challenge.Kind.genre)
                    }
                    .pickerStyle(.segmented)
                }
                if kind == .genre {
                    Section {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                            ForEach(Genre.allCases) { g in
                                Button { genre = g } label: {
                                    VStack(spacing: 2) {
                                        IconArt(layers: g.picture).frame(width: 54, height: 54)
                                        Text(g.title).font(.footnote.weight(.semibold))
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                                    .background(genre == g ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 16))
                                    .overlay { if genre == g { RoundedRectangle(cornerRadius: 16).stroke(Color.accentColor, lineWidth: 2.5) } }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(genre == g ? .isSelected : [])
                            }
                        }
                    }
                }
                Section {
                    Stepper(value: Binding(get: { amount }, set: { amounts[kind] = $0 }), in: step...2000 * step, step: step) {
                        Text(name(of: amount)).font(.headline)
                    }
                    DatePicker("Finish by", selection: $until, in: today..., displayedComponents: .date)
                }
                Section {
                    Button("Start challenge") { start() }.frame(maxWidth: .infinity)
                } footer: {
                    if kind == .genre { Text("Books count by their genre. It is suggested when you add a book, and you can change it.") }
                }
            }
            .navigationTitle("New challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
    }

    private var step: Int { kind == .pages ? 25 : kind == .minutes ? 30 : 1 }

    private func name(of amount: Int) -> String {
        switch kind {
        case .pages: amount.of("page")
        case .minutes: amount.of("minute")
        case .books: amount.of("book")
        default: amount.of("\(genre.title.lowercased()) book")
        }
    }

    private func start() {
        settings.value.challenges.append(Challenge(name: name, kind: kind, amount: amount, genre: kind == .genre ? genre : nil,
                                                   from: Stats.dayKey(today, .current), to: Stats.dayKey(until, .current)))
        dismiss()
    }
}

struct BadgeShelf: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.dismiss) private var dismiss
    @Query private var books: [Book]

    private let columns = Array(repeating: GridItem(.flexible(), alignment: .top), count: 3)

    var body: some View {
        let infos = books.map { BookInfo($0) }
        let badges = Badge.all(stats, books: infos)
        let won = settings.value.challenges.map { ($0, $0.progress(stats, books: infos)) }.filter { $0.1.completed != nil }
            .sorted { ($0.1.completed ?? .distantPast) > ($1.1.completed ?? .distantPast) }
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Card {
                        LazyVGrid(columns: columns, spacing: 18) {
                            ForEach(badges) { badge in
                                tile(badge.name, badge.isEarned ? "Earned" : "\(badge.done) of \(badge.total)",
                                     Medal(picture: badge.picture, color: badge.color.color, isEarned: badge.isEarned))
                                    .accessibilityHint(badge.how)
                            }
                        }
                    }
                    if !won.isEmpty {
                        Text("Challenges you finished").font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                        Card {
                            LazyVGrid(columns: columns, spacing: 18) {
                                ForEach(won, id: \.0.id) { challenge, progress in
                                    tile(challenge.name, (progress.completed ?? Date()).formatted(.dateTime.day().month()),
                                         Medal(picture: challenge.picture, color: challenge.color.color))
                                }
                            }
                        }
                    }
                    Text("Genre explorer: finish books from five different genres.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Badges")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
    }

    private func tile(_ name: String, _ detail: String, _ medal: Medal) -> some View {
        VStack(spacing: 4) {
            medal.frame(width: 84, height: 84).environment(\.colorScheme, .light)
            Text(name).font(.footnote.weight(.bold)).multilineTextAlignment(.center)
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
