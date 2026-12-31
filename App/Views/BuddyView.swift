import SwiftUI
import SwiftData

/// One book read together: the plan, notes in the margin, and what you each made of it.
struct BuddyView: View {
    var buddy: Profile.Buddy

    private enum Page: String, CaseIterable { case plan = "Plan", margins = "Margins", us = "Us" }

    @EnvironmentObject private var session: SessionManager
    @Environment(\.openURL) private var openURL
    @State private var together = TogetherStore.shared
    @State private var page = Page.plan
    @State private var note = ""
    @State private var quote = ""
    @State private var guess = ""

    private static let feelings = ["😴", "🙂", "😮", "😭", "🤬"]

    private var mine: Profile.Read { together.saved.reads[buddy.id] ?? .init() }
    /// The others who joined this one.
    private var readers: [(person: Profile, read: Profile.Read)] {
        together.friends.compactMap { person in person.reads?[buddy.id].map { (person, $0) } }
    }
    private var week: Int { max(1, Int(Date().timeIntervalSince(buddy.started) / (7 * 86_400)) + 1) }
    private var mark: Double? { buddy.weeks > 0 ? min(1, Double(week) / Double(buddy.weeks)) : nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Page", selection: $page) {
                    ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                switch page {
                case .plan: plan
                case .margins: margins
                case .us: us
                }
            }
            .padding(16)
        }
        .foregroundStyle(Color.ink)
        .pastel(Pastel.lilac, Pastel.lilacLow)
        .navigationTitle(buddy.title)
        .navigationBarTitleDisplayMode(.inline)
        .keepsTogetherFresh()
    }

    private func percent(_ value: Double) -> String { "\(Int(value * 100))%" }

    // MARK: Plan

    @ViewBuilder private var plan: some View {
        VStack(spacing: 10) {
            row("You", mine.percent, color: together.saved.color)
            ForEach(readers, id: \.person.member) { row($0.person.name, $0.read.percent, color: $0.person.color ?? 2) }
            if let mark {
                Text(mine.percent >= mark ? "You're on track for week \(min(week, buddy.weeks))."
                     : "\(percent(mark - mine.percent)) to this week's mark.")
                    .font(.footnote.bold()).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .panel()
        VStack(alignment: .leading, spacing: 14) {
            ForEach(TogetherStore.checkpoints, id: \.self) { point in
                let reached = mine.percent >= Double(point) / 100 - 0.005
                HStack(spacing: 12) {
                    Image(systemName: reached ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(reached ? CoverColor.green.color : CoverColor.plum.color).font(.title3)
                    VStack(alignment: .leading) {
                        Text(point == 100 ? "The end" : "To \(point)%").font(.subheadline.bold())
                        if buddy.weeks > 0,
                           let due = Calendar.current.date(byAdding: .day, value: Int((Double(point) / 100 * Double(buddy.weeks * 7)).rounded()), to: buddy.started) {
                            Text("By \(due.formatted(.dateTime.day().month()))").font(.caption)
                        }
                    }
                }
            }
        }
        .panel()
        Toggle("Tell them I'm waiting here", isOn: Binding(get: { mine.isWaiting },
                                                          set: { on in together.change { $0.reads[buddy.id]?.isWaiting = on } }))
            .font(.subheadline.bold()).panel()
        ForEach(readers.filter { $0.read.isWaiting }, id: \.person.member) { reader in
            Text("⏸ \(reader.person.name) is waiting for you at \(percent(reader.read.percent)).").font(.subheadline.bold()).panel()
        }
        if let book = together.book(for: buddy) {
            Button("Read now", systemImage: "timer") {
                if session.state == nil { session.start(book) }
                if let url = URL(string: "readinglog://reading") { openURL(url) }
            }
            .inkButton().controlSize(.large)
        } else {
            Button("Add it to my library") { together.join(buddy) }.inkButton()
        }
    }

    private func row(_ name: String, _ value: Double, color: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name).font(.subheadline.bold())
                Spacer()
                Text(percent(value)).font(.title3.weight(.heavy))
            }
            ProgressLine(value: value, color: (CoverColor(rawValue: color) ?? .tomato).color)
        }
    }

    // MARK: Margins

    private struct Margin: Identifiable {
        var member: String
        var name: String
        var note: Profile.Note
        var id: String { note.id }
    }

    private var allNotes: [Margin] {
        var all: [Margin] = []
        for note in mine.notes { all.append(Margin(member: together.saved.member, name: "You", note: note)) }
        for reader in readers {
            for note in reader.read.notes { all.append(Margin(member: reader.person.member, name: reader.person.name, note: note)) }
        }
        return all.sorted { (first: Margin, second: Margin) -> Bool in first.note.at < second.note.at }
    }

    /// Strict keeps what lies ahead of you out of sight.
    private func isAhead(_ margin: Margin) -> Bool {
        buddy.strict && margin.member != together.saved.member && margin.note.at > mine.percent + 0.005
    }

    private func hearts(_ key: String) -> Int {
        var count = together.saved.reactions[key] == nil ? 0 : 1
        for friend in together.friends where friend.reactions?[key] != nil { count += 1 }
        return count
    }

    @ViewBuilder private var margins: some View {
        let all: [Margin] = allNotes
        let hidden: [Margin] = all.filter { isAhead($0) }
        let shown: [Margin] = all.filter { !isAhead($0) }
        ForEach(shown) { margin in
            let key: String = TogetherStore.key(margin.member, margin.note.id)
            let count: Int = hearts(key)
            VStack(alignment: .leading, spacing: 6) {
                if !margin.note.quote.isEmpty { Text("\u{201C}\(margin.note.quote)\u{201D}").font(.headline) }
                Text("\(margin.name) · \(percent(margin.note.at))").font(.caption.bold())
                Text(margin.note.text)
                Button(count > 0 ? "❤️ \(count)" : "❤️") { together.react("❤️", to: margin.note.id, of: margin.member) }
                    .buttonStyle(.plain).padding(.horizontal, 12).padding(.vertical, 5).background(Pastel.soft, in: .capsule)
            }
            .panel()
        }
        if let next = hidden.first {
            Text("🔒 \(hidden.count.of("note")) ahead of you. The next opens at \(percent(next.note.at)).").font(.subheadline.bold()).panel()
        }
        if all.isEmpty { Text("Nothing in the margins yet. What did you just read?").font(.subheadline).panel() }
        VStack(spacing: 8) {
            TextField("Write at \(percent(mine.percent))…", text: $note, axis: .vertical).textFieldStyle(.roundedBorder)
            TextField("A line from the book (optional)", text: $quote, axis: .vertical).textFieldStyle(.roundedBorder)
            Button("Add note") {
                together.addNote(note, quote: quote, to: buddy)
                note = ""
                quote = ""
            }
            .inkButton().disabled(note.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .panel()
    }

    // MARK: Us

    @ViewBuilder private var us: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How will it end?").font(.headline)
            if mine.guess.isEmpty {
                Text("Your guess is sealed until you each reach the last page.").font(.footnote)
                TextField("I think…", text: $guess, axis: .vertical).textFieldStyle(.roundedBorder)
                Button("Seal my guess") { together.change { $0.reads[buddy.id]?.guess = String(guess.prefix(300)) } }
                    .inkButton().disabled(guess.trimmingCharacters(in: .whitespaces).isEmpty)
            } else {
                Text("You: \(mine.guess)")
                ForEach(readers.filter { !$0.read.guess.isEmpty }, id: \.person.member) { reader in
                    Text(mine.percent >= 0.995 ? "\(reader.person.name): \(reader.read.guess)" : "🔒 \(reader.person.name) has sealed a guess")
                }
            }
        }
        .panel()
        ForEach(TogetherStore.checkpoints.filter { mine.percent >= Double($0) / 100 - 0.005 }, id: \.self) { point in
            checkpoint(String(point))
        }
        if mine.percent < 0.245 { Text("Questions open at 25%.").font(.subheadline.bold()).panel() }
        if mine.percent >= 0.995 {
            VStack(alignment: .leading, spacing: 8) {
                Text("You finished").font(.headline)
                Text(verdict("You", mine.rating))
                ForEach(readers.filter { $0.read.percent >= 0.995 }, id: \.person.member) { reader in
                    Text(verdict(reader.person.name, reader.read.rating))
                }
                Text("Rate it from the book's page in your Library.").font(.footnote)
            }
            .panel()
        }
    }

    private func verdict(_ name: String, _ rating: Double) -> String {
        let stars: String = rating > 0 ? "\(rating.formatted()) ★" : "not rated yet"
        return "\(name): \(stars)"
    }

    private func checkpoint(_ point: String) -> some View {
        let felt = mine.feelings[point]
        return VStack(alignment: .leading, spacing: 8) {
            Text(point == "100" ? "The end" : "At \(point)%").font(.headline)
            Text("How did this part feel?").font(.subheadline)
            HStack {
                ForEach(Self.feelings, id: \.self) { emoji in
                    Button(emoji) { together.change { $0.reads[buddy.id]?.feelings[point] = emoji } }
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(felt == emoji ? CoverColor.plum.color : Pastel.soft, in: .capsule)
                }
            }
            .buttonStyle(.plain)
            FavouriteField(text: mine.favourites[point] ?? "") { new in together.change { $0.reads[buddy.id]?.favourites[point] = new } }
            // Theirs show once you have answered, so neither of you follows the other.
            if felt != nil {
                ForEach(readers.filter { $0.read.feelings[point] != nil }, id: \.person.member) { reader in
                    Text("\(reader.person.name): \(reader.read.feelings[point] ?? "") \(reader.read.favourites[point] ?? "")")
                }
            }
        }
        .panel()
    }
}

/// Saves when you are done with it, not on every letter.
private struct FavouriteField: View {
    var text: String
    var save: (String) -> Void
    @State private var typed = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("Favourite character so far", text: $typed)
            .textFieldStyle(.roundedBorder)
            .focused($isFocused)
            .onChange(of: text, initial: true) { typed = text }
            .onChange(of: isFocused) { if !isFocused { commit() } }
            .onDisappear(perform: commit)
            .onSubmit(commit)
            .submitLabel(.done)
    }

    private func commit() {
        let new = String(typed.prefix(60))
        if new != text { save(new) }
    }
}

struct NewBuddyView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var together = TogetherStore.shared
    @State private var chosen: UUID?
    @State private var weeks = 4
    @State private var strict = true

    var body: some View {
        NavigationStack {
            Form {
                Picker("What shall we read?", selection: $chosen) {
                    ForEach(books.filter { $0.status != .finished }) { Text($0.title).tag(Optional($0.id)) }
                }
                .pickerStyle(.inline)
                Picker("How fast?", selection: $weeks) {
                    Text("2 weeks").tag(2)
                    Text("4 weeks").tag(4)
                    Text("No rush").tag(0)
                }
                Section {
                    Toggle("Hide notes until you get there", isOn: $strict)
                } footer: { Text("Add the book to Up next in your Library first if it isn't listed.") }
            }
            .navigationTitle("New buddy read")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Invite", systemImage: "checkmark") {
                        if let book = books.first(where: { $0.id == chosen }) { together.startBuddy(book, weeks: weeks, strict: strict) }
                        dismiss()
                    }
                    .disabled(chosen == nil)
                }
            }
        }
    }
}
