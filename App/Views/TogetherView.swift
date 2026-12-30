import SwiftUI
import SwiftData

struct TogetherView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Environment(\.scenePhase) private var scenePhase
    @Query private var books: [Book]
    @State private var together = TogetherStore.shared
    @State private var name = ""
    @State private var pasted = ""
    @State private var isJoining = false
    @State private var isBadCode = false
    @State private var showInvite = false
    @State private var showGoal = false
    @State private var goal = 500

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !TogetherStore.isAvailable {
                        ContentUnavailableView("Not switched on yet", systemImage: "icloud.slash",
                                               description: Text("This build was made without iCloud. The steps to switch it on come with the app's notes."))
                    } else if together.code == nil {
                        welcome
                    } else {
                        group
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .refreshable { await together.refresh() }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Together")
            .toolbar {
                if together.code != nil {
                    Button("Invite and privacy", systemImage: "person.badge.plus") { showInvite = true }
                }
            }
            .sheet(isPresented: $showInvite) { InviteView().closesForSession() }
            .alert("Join a group", isPresented: $isJoining) {
                TextField("Paste the invite code", text: $pasted)
                Button("Join") { isBadCode = !together.join(pasted, name: cleanName) }
                Button("Cancel", role: .cancel) {}
            }
            .alert("That isn't an invite code", isPresented: $isBadCode) {} message: { Text("Copy the whole invite message and paste it.") }
            .alert("Pages this week, together", isPresented: $showGoal) {
                TextField("Pages", value: $goal, format: .number).keyboardType(.numberPad)
                Button("Set") {
                    together.change { $0.shared = .init(pages: min(100_000, max(1, goal)), week: TogetherStore.weekKey(today), setAt: Date()) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .task(id: scenePhase) { if scenePhase == .active { await together.refresh() } }
            .onChange(of: together.pendingCode, initial: true) {
                if let code = together.pendingCode { pasted = code }
            }
        }
    }

    private var cleanName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "A reader" : String(trimmed.prefix(30))
    }

    private var welcome: some View {
        Card {
            VStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach([CoverColor.tomato, .blue], id: \.self) { color in
                        CompanionView(companion: settings.value.companion, layers: [FillLayer(id: "a", color: color, top: 0.6)],
                                      detail: .glasses, base: Color(.systemGray5))
                            .frame(width: 90, height: 96)
                    }
                }
                Text("Read with your partner or friends").font(.title3.bold()).multilineTextAlignment(.center)
                Text("Send them a private invite code. No account to make.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                TextField("Your name", text: $name)
                    .textFieldStyle(.roundedBorder).textContentType(.givenName)
                if let code = together.pendingCode {
                    Button("Join the group you were invited to") { isBadCode = !together.join(code, name: cleanName) }
                        .buttonStyle(.glassProminent).controlSize(.large)
                } else {
                    Button("Start a group") { together.startGroup(name: cleanName); showInvite = true }
                        .buttonStyle(.glassProminent).controlSize(.large)
                }
                Button("Join with a code") { isJoining = true }.buttonStyle(.glass)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var group: some View {
        let me = TogetherStore.profile(together.saved, context: books.first?.modelContext ?? Store.container.mainContext,
                                       settings: settings.value, now: today)
        if let problem = together.problem {
            Label(problem, systemImage: "exclamationmark.icloud").font(.subheadline).foregroundStyle(.secondary)
        }
        person(me, isMe: true)
        ForEach(together.friends) { person($0, isMe: false) }
        if together.friends.isEmpty {
            Card {
                VStack(spacing: 8) {
                    Text("Nobody else is here yet").font(.headline)
                    Text("Send your invite code, then pull down to look again.").font(.subheadline).foregroundStyle(.secondary)
                    Button("Invite someone") { showInvite = true }.buttonStyle(.glassProminent)
                }
                .frame(maxWidth: .infinity)
            }
        }
        sharedCard(me)
    }

    private func person(_ profile: Profile, isMe: Bool) -> some View {
        let isToday = profile.day == Stats.dayKey(today, .current)
        let total = isToday ? profile.total ?? 0 : 0
        let layers = isToday ? (profile.layers ?? []).enumerated().map {
            FillLayer(id: "\($0.offset)", color: CoverColor(rawValue: $0.element.color) ?? .tomato, top: $0.element.top)
        } : []
        let picture = profile.companion.flatMap(Companion.init(rawValue:)) ?? .cat
        let cheeredMe = !isMe && profile.cheers[together.saved.member] == Stats.dayKey(today, .current)
        return Card {
            HStack(spacing: 14) {
                if profile.companion != nil {
                    CompanionView(companion: picture, layers: layers, detail: .glasses, base: Color(.systemGray5))
                        .frame(width: 72, height: 82)
                        .clipShape(.rect(cornerRadius: picture.kind == .scene ? 12 : 0))
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(isMe ? "You" : profile.name).font(.title3.bold())
                        Spacer()
                        if let streak = profile.streak { Label(streak.of("day"), systemImage: "flame.fill").font(.footnote.bold()) }
                    }
                    if let book = profile.bookTitle { Text(book).font(.subheadline).lineLimit(1) }
                    if let goal = profile.goal {
                        Text("\(total) of \(goal) \(profile.unit ?? "pages") today").font(.subheadline).foregroundStyle(.secondary)
                        ProgressLine(value: Double(total) / Double(max(1, goal)), color: (layers.last?.color ?? .tomato).color)
                    }
                    ForEach(profile.challenges ?? [], id: \.name) { item in
                        Text("\(item.name): \(item.done) of \(item.total)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    if cheeredMe { Label("Cheered you on", systemImage: "hands.clap.fill").font(.footnote.bold()) }
                    if !isMe {
                        let done = together.saved.cheers[profile.member] == Stats.dayKey(today, .current)
                        Button(done ? "Cheered" : "Cheer on", systemImage: "hands.clap") {
                            together.change { $0.cheers[profile.member] = Stats.dayKey(today, .current) }
                        }
                        .buttonStyle(.glass).disabled(done)
                    }
                }
            }
        }
    }

    private func contributions(_ me: Profile, week: String) -> [(name: String, pages: Int)] {
        var people: [(name: String, pages: Int)] = [("You", me.weekPages ?? 0)]
        for friend in together.friends {
            // Numbers from an earlier week don't count towards this one.
            let isCurrent = TogetherStore.weekKey(Stats.day(friend.day, .current) ?? .distantPast) == week
            people.append((friend.name, isCurrent ? friend.weekPages ?? 0 : 0))
        }
        return people
    }

    @ViewBuilder private func sharedCard(_ me: Profile) -> some View {
        let week = TogetherStore.weekKey(today)
        if let shared = together.sharedGoal(week: week) {
            let people = contributions(me, week: week)
            let sum = people.reduce(0) { $0 + $1.pages }
            VStack(alignment: .leading, spacing: 10) {
                Text("Shared challenge").font(.footnote.bold())
                Text("\(shared.pages.of("page")) this week").font(.title3.bold())
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(people.indices, id: \.self) { i in
                            CoverColor.allCases[(i * 2) % CoverColor.allCases.count].color
                                .frame(width: geo.size.width * min(1, Double(people[i].pages) / Double(max(sum, shared.pages))))
                        }
                        Spacer(minLength: 0)
                    }
                    .background(.white)
                    .clipShape(.capsule)
                }
                .frame(height: 16)
                Text(people.map { "\($0.name) \($0.pages)" }.joined(separator: " · ")).font(.subheadline.weight(.semibold))
                Text(sum >= shared.pages ? "Done, together!" : "\(shared.pages - sum) to go").font(.subheadline)
                Button("Change the goal") { goal = shared.pages; showGoal = true }.buttonStyle(.glass)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Color.ink)
            .background(Color.sun, in: .rect(cornerRadius: 26))
        } else {
            Button("Set a page goal for this week", systemImage: "flag") { showGoal = true }.buttonStyle(.glass).controlSize(.large)
        }
    }
}

struct InviteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var together = TogetherStore.shared
    @State private var confirmLeave = false

    private var message: String {
        "Read with me in Reading Log. Open Together, tap \u{201C}Join with a code\u{201D} and paste this: \(together.saved.code ?? "")"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ShareLink(item: message) { Label("Send the invite", systemImage: "square.and.arrow.up") }
                    Button("Copy the invite", systemImage: "doc.on.doc") { UIPasteboard.general.string = message }
                } footer: { Text("Anyone with this code can join and see what you share, so only send it to people you trust.") }
                Section("What they can see") {
                    toggle("Today's picture", \.sharesPicture)
                    toggle("Streak", \.sharesStreak)
                    toggle("Current book", \.sharesBook)
                    toggle("Challenge progress", \.sharesChallenges)
                }
                Section {
                    Label("Notes, quotes and reviews are never shared. Your pages this week are, for the shared goal.", systemImage: "lock")
                        .font(.footnote)
                }
                Section {
                    Button("Leave the group", role: .destructive) { confirmLeave = true }
                }
            }
            .navigationTitle("Invite and privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
            .confirmationDialog("Leave this group?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive) {
                    Task {
                        await together.leave()
                        dismiss()
                    }
                }
            } message: { Text("What you shared is removed. You can join again with the code.") }
        }
    }

    private func toggle(_ title: String, _ path: WritableKeyPath<TogetherStore.Saved, Bool>) -> some View {
        Toggle(title, isOn: Binding(get: { together.saved[keyPath: path] }, set: { on in together.change { $0[keyPath: path] = on } }))
    }
}
