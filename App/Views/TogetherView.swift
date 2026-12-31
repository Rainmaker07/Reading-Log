import SwiftUI
import SwiftData

/// The colours of Together, which stay bright whatever the phone's appearance, as Today's do.
enum Pastel {
    static let sunLow = Color(hex: 0xFFB82E)
    static let lilac = Color(hex: 0xC9B8F0), lilacLow = Color(hex: 0xB5A0E6)
    static let rose = Color(hex: 0xF9BFD0), roseLow = Color(hex: 0xF4A6BD)
    static let soft = Color(hex: 0xF4EEE0)
}

extension View {
    /// A bright ground with a curve, and dark text on it.
    func pastel(_ ground: Color, _ low: Color) -> some View {
        background {
            ZStack(alignment: .bottom) {
                ground
                Ellipse().fill(low).frame(height: 620).padding(.horizontal, -90).offset(y: 120)
            }
            .ignoresSafeArea()
        }
        .environment(\.colorScheme, .light)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(Color.ink)
    }

    func panel(padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: .rect(cornerRadius: 24))
    }
}

/// The dark button of these screens. Their text is dark too, so the button's own has to be set.
private struct InkButton: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.buttonStyle(.glassProminent).foregroundStyle(isEnabled ? Color.white : Color.ink.opacity(0.5))
    }
}

extension View {
    func inkButton() -> some View { modifier(InkButton()) }
}

/// A round letter in someone's colour.
struct Avatar: View {
    var profile: Profile
    var body: some View {
        Text(profile.name.prefix(1).uppercased())
            .font(.subheadline.weight(.heavy)).foregroundStyle((CoverColor(rawValue: profile.color ?? 0) ?? .tomato).text)
            .frame(width: 34, height: 34)
            .background((CoverColor(rawValue: profile.color ?? 0) ?? .tomato).color, in: .circle)
            .accessibilityHidden(true)
    }
}

/// Someone's picture, filled with today's reading.
struct Portrait: View {
    var profile: Profile
    var today: Date
    var height: CGFloat
    var book = false

    var body: some View {
        let isToday = profile.day == Stats.dayKey(today, .current)
        let picture = profile.companion.flatMap(Companion.init(rawValue:)) ?? .cat
        let layers: [FillLayer] = fill(isToday ? profile.layers ?? [] : [])
        CompanionView(companion: picture, layers: layers, detail: .full,
                      book: book ? CoverColor(rawValue: profile.color ?? 0) : nil, base: Color(hex: 0xFFF6DD))
            .frame(width: height * 0.9, height: height)
            .clipShape(.rect(cornerRadius: picture.kind == .scene ? 16 : 0))
    }

    private func fill(_ shared: [Profile.Layer]) -> [FillLayer] {
        var layers: [FillLayer] = []
        for (i, layer) in shared.enumerated() {
            layers.append(FillLayer(id: "\(i)", color: CoverColor(rawValue: layer.color) ?? .tomato, top: layer.top))
        }
        return layers
    }
}

struct TogetherView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Environment(\.scenePhase) private var scenePhase
    @State private var together = TogetherStore.shared
    @State private var name = ""
    @State private var pasted = ""
    @State private var isJoining = false
    @State private var isBadCode = false
    @State private var showInvite = false
    @State private var showGoal = false
    @State private var showNewBuddy = false
    @State private var goal = 500
    @State private var isVisible = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !TogetherStore.isAvailable {
                        ContentUnavailableView("Not switched on yet", systemImage: "icloud.slash",
                                               description: Text("This build was made without the sharing keys."))
                    } else if together.code == nil {
                        welcome
                    } else {
                        group(together.myProfile)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .refreshable { await together.refresh() }
            .foregroundStyle(Color.ink)
            .pastel(.sun, Pastel.sunLow)
            .navigationTitle("Together")
            .toolbar {
                if together.code != nil {
                    Button("Invite and privacy", systemImage: "person.badge.plus") { showInvite = true }
                }
            }
            .sheet(isPresented: $showInvite) { InviteView().closesForSession() }
            .sheet(isPresented: $showNewBuddy) { NewBuddyView().closesForSession() }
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
            // Looks again every so often while you are here.
            .task(id: scenePhase == .active && isVisible) {
                while scenePhase == .active, isVisible, !Task.isCancelled {
                    await together.refresh()
                    try? await Task.sleep(for: .seconds(20))
                }
            }
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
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
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach([CoverColor.tomato, .blue], id: \.self) { color in
                    CompanionView(companion: settings.value.companion, layers: [FillLayer(id: "a", color: color, top: 0.6)],
                                  detail: .full, base: Color(hex: 0xFFF6DD))
                        .frame(width: 90, height: 96)
                }
            }
            Text("Read with your partner or friends").font(.title3.bold()).multilineTextAlignment(.center)
            Text("Send them a private invite code. No account to make.").font(.subheadline).multilineTextAlignment(.center)
            TextField("Your name", text: $name)
                .textFieldStyle(.roundedBorder).textContentType(.givenName)
            if let code = together.pendingCode {
                Button("Join the group you were invited to") { isBadCode = !together.join(code, name: cleanName) }
                    .inkButton().controlSize(.large)
            } else {
                Button("Start a group") { together.startGroup(name: cleanName); showInvite = true }
                    .inkButton().controlSize(.large)
            }
            Button("Join with a code") { isJoining = true }.buttonStyle(.glass)
        }
        .panel(padding: 20)
    }

    // MARK: The group

    @ViewBuilder private func group(_ me: Profile) -> some View {
        let friends = together.friends
        if let problem = together.problem {
            Label(problem, systemImage: "exclamationmark.icloud").font(.subheadline.weight(.semibold)).panel(padding: 12)
        }
        ForEach(friends.filter { $0.nudges?[me.member].map(Calendar.current.isDateInToday) == true }) { friend in
            Text("📚 \(friend.name) is nudging you to read").font(.headline).panel()
        }
        if let pair = friends.map({ TogetherStore.pairStreak(me.days ?? [], $0.days ?? [], today: today) }).max(), pair > 0 {
            Text("Pair streak: \(pair.of("day")) 🔥").font(.subheadline.bold()).frame(maxWidth: .infinity, alignment: .leading)
        }

        NavigationLink { ReadingRoomView() } label: {
            let shown: [Profile] = [me] + Array(friends.prefix(friends.count > 2 ? 2 : 1))
            HStack(alignment: .top, spacing: 8) {
                ForEach(shown) { person in summary(person, isMe: person.member == me.member, isSmall: friends.count > 1) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reading-room")

        if friends.isEmpty {
            VStack(spacing: 8) {
                Text("Nobody else is here yet").font(.headline)
                Text("Send your invite code, then pull down to look again.").font(.subheadline)
                Button("Invite someone") { showInvite = true }.inkButton()
            }
            .frame(maxWidth: .infinity).panel()
        }
        ForEach(friends) { actions($0, me: me.member) }

        goalCard(me)
        buddyCard
        FeedView(me: me)
    }

    private func summary(_ person: Profile, isMe: Bool, isSmall: Bool) -> some View {
        let total: Int = person.day == Stats.dayKey(today, .current) ? person.total ?? 0 : 0
        let number: String = person.goal == nil ? "–" : "\(total)"
        let name: String = isMe ? "You" : person.name
        return VStack(spacing: 2) {
            Portrait(profile: person, today: today, height: isSmall ? 120 : 170)
            Text(number).font(.system(size: 38, weight: .heavy)).monospacedDigit()
            Text(name).font(.subheadline.bold()).lineLimit(1)
            if let goal = person.goal {
                let line: String = total >= goal ? "full!" : "of \(goal) \(person.unit ?? "pages")"
                Text(line).font(.footnote.weight(.semibold))
            }
            if let streak = person.streak { Label(streak.of("day"), systemImage: "flame.fill").font(.footnote.bold()) }
        }
        .frame(maxWidth: .infinity)
    }

    private func actions(_ friend: Profile, me: String) -> some View {
        let day: String = Stats.dayKey(today, .current)
        let cheered = together.saved.cheers[friend.member] == day
        let nudged = together.isNudged(friend.member)
        let cheer: String = cheered ? "Cheered" : "👏 Cheer \(friend.name)"
        return HStack(spacing: 8) {
            Button(cheer) { together.cheer(friend.member, day: day) }.disabled(cheered)
            Button(nudged ? "Nudged" : "📚 Nudge") { together.nudge(friend.member) }.disabled(nudged)
            if friend.cheers[me] == day { Text("cheered you 👏").font(.footnote.bold()) }
        }
        .buttonStyle(.glass)
    }

    private struct Part { var name: String; var pages: Int; var color: Int }

    private func parts(_ me: Profile, week: String) -> [Part] {
        var all: [Part] = [Part(name: "You", pages: me.weekPages ?? 0, color: me.color ?? 0)]
        for friend in together.friends {
            // Numbers from an earlier week don't count towards this one.
            let isCurrent = TogetherStore.weekKey(Stats.day(friend.day, .current) ?? .distantPast) == week
            all.append(Part(name: friend.name, pages: isCurrent ? friend.weekPages ?? 0 : 0, color: friend.color ?? 2))
        }
        return all
    }

    @ViewBuilder private func goalCard(_ me: Profile) -> some View {
        let week = TogetherStore.weekKey(today)
        if let shared = together.sharedGoal(week: week) {
            let people: [Part] = parts(me, week: week)
            let sum: Int = people.reduce(0) { $0 + $1.pages }
            let line: String = people.map { "\($0.name) \($0.pages)" }.joined(separator: " · ")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("This week, together").font(.footnote.bold())
                    Spacer()
                    Text("\(sum) of \(shared.pages)").font(.footnote.bold())
                }
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(people.indices, id: \.self) { i in
                            (CoverColor(rawValue: people[i].color) ?? .tomato).color
                                .frame(width: geo.size.width * min(1, Double(people[i].pages) / Double(max(sum, shared.pages))))
                        }
                        Spacer(minLength: 0)
                    }
                    .background(Pastel.soft)
                    .clipShape(.capsule)
                }
                .frame(height: 16)
                Text(line).font(.subheadline.weight(.semibold))
                Text(sum >= shared.pages ? "Done, together!" : "\(shared.pages - sum) to go").font(.subheadline)
                Button("Change the goal") { goal = shared.pages; showGoal = true }.buttonStyle(.glass)
            }
            .panel()
        } else {
            Button("Set a page goal for this week", systemImage: "flag") { showGoal = true }.buttonStyle(.glass).controlSize(.large)
        }
    }

    @ViewBuilder private var buddyCard: some View {
        if let buddy = together.currentBuddy {
            NavigationLink { BuddyView(buddy: buddy) } label: {
                HStack(spacing: 12) {
                    CoverView(title: buddy.title, author: buddy.author, color: CoverColor(rawValue: buddy.color) ?? .teal,
                              data: together.book(for: buddy)?.coverData, width: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Buddy read").font(.footnote.bold()).foregroundStyle(CoverColor.plum.color)
                        Text(buddy.title).font(.headline).lineLimit(2)
                        Text("You are at \(Int((together.saved.reads[buddy.id]?.percent ?? 0) * 100))%").font(.footnote.weight(.semibold))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .panel()
            }
            .buttonStyle(.plain)
        }
        if let invite = together.invitation {
            VStack(alignment: .leading, spacing: 8) {
                Text("Buddy read invitation").font(.footnote.bold()).foregroundStyle(CoverColor.plum.color)
                Text("\(invite.title) by \(invite.author)").font(.headline)
                Button("Read it too") { together.join(invite) }.inkButton()
            }
            .panel()
        }
        Button("Start a buddy read", systemImage: "person.2.wave.2") { showNewBuddy = true }.buttonStyle(.glass).controlSize(.large)
    }
}

struct InviteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var together = TogetherStore.shared
    @State private var confirmLeave = false
    @State private var copied = false

    private var message: String {
        "Read with me in Reading Log. Open Together, tap \u{201C}Join with a code\u{201D} and paste this: \(together.saved.code ?? "")"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ShareLink(item: message) { Label("Send the invite", systemImage: "square.and.arrow.up") }
                    Button(copied ? "Code copied" : "Copy the invite code", systemImage: copied ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = together.saved.code
                        copied = true
                    }
                    // Lights up for a moment, so you can see the tap worked.
                    .listRowBackground(copied ? Color.accentColor.opacity(0.22) : nil)
                    .sensoryFeedback(.success, trigger: copied) { _, now in now }
                    .task(id: copied) {
                        guard copied else { return }
                        try? await Task.sleep(for: .seconds(2))
                        if !Task.isCancelled { copied = false }
                    }
                } footer: { Text("Anyone with this code can join and see what you share, so only send it to people you trust.") }
                Section("You") {
                    TextField("Your name", text: Binding(get: { together.saved.name },
                                                         set: { new in together.change { $0.name = String(new.prefix(30)) } }))
                    Picker("Your picture", selection: binding(\.picture)) {
                        Text("Same as Today").tag("")
                        ForEach(Companion.allCases.filter { $0.kind == .creature && (!$0.isForTogether || SettingsStore.shared.value.unlocked.contains($0.rawValue)) }, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                    }
                    Picker("Your colour", selection: binding(\.color)) {
                        ForEach(CoverColor.allCases) { Text($0.name).tag($0.rawValue) }
                    }
                }
                Section("What they can see") {
                    toggle("Today's picture", \.sharesPicture)
                    toggle("Streak and reading days", \.sharesStreak)
                    toggle("Current book", \.sharesBook)
                    toggle("Finished books and ratings", \.sharesFinished)
                    toggle("Challenge progress", \.sharesChallenges)
                }
                Section {
                    Label("Your log, reading notes and reviews are never shared. Your pages this week and month are, and what you write here in Together.",
                          systemImage: "lock")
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

    private func binding<T>(_ path: WritableKeyPath<TogetherStore.Saved, T>) -> Binding<T> {
        Binding(get: { together.saved[keyPath: path] }, set: { new in together.change { $0[keyPath: path] = new } })
    }

    private func toggle(_ title: String, _ path: WritableKeyPath<TogetherStore.Saved, Bool>) -> some View {
        Toggle(title, isOn: binding(path))
    }
}
