import SwiftUI
import SwiftData

/// Asks what page you are on, with a ruler you can spin.
struct LogSheet: View {
    let book: Book
    /// Time from a session, or nil when logging by hand.
    let seconds: Int?
    /// Called after saving, with the book if this finished it.
    var onSave: (Book?) -> Void

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int
    @State private var minutes: Int
    /// Place in an audiobook, in seconds.
    @State private var position: Int
    @State private var timeEdited = false
    @State private var positionEdited = false
    @State private var note = ""
    @State private var isQuote = false
    @State private var quotePage: Int?
    @State private var isTyping = false
    @State private var typed: Int?
    @State private var typedMinutes: Int?
    @State private var date = Date()
    @State private var dateEdited = false
    @State private var isAskingPages = false

    init(book: Book, seconds: Int?, onSave: @escaping (Book?) -> Void) {
        self.book = book
        self.seconds = seconds
        self.onSave = onSave
        _page = State(initialValue: book.currentPage)
        _minutes = State(initialValue: Int((Double(seconds ?? 0) / 60).rounded()))
        let heard = Int(Double(seconds ?? 0) * book.speed)
        _position = State(initialValue: min(book.lastPosition, book.audioPosition + heard))
    }

    /// Print books only. Remembered for each book, as one may be on an e-reader and another on paper.
    private var byPercent: Bool {
        // Books without a choice of their own follow the one made before it was kept per book.
        settings.value.percentBooks[book.id.uuidString] ?? UserDefaults.standard.bool(forKey: "logByPercent")
    }
    private var byPercentBinding: Binding<Bool> {
        Binding(get: { byPercent }, set: { settings.value.percentBooks[book.id.uuidString] = $0 })
    }
    private var question: String {
        book.isAudio ? "Where are you up to?" : byPercent ? "How far are you?" : "What page are you on?"
    }

    private var added: Int { max(0, page - book.currentPage) }
    private var advance: Int { max(0, position - book.audioPosition) }
    /// Anything typed or moved by hand. Time from a session is kept either way.
    private var hasChanges: Bool { page != book.currentPage || timeEdited || dateEdited || positionEdited || !note.isEmpty }
    private var canSave: Bool { added > 0 || advance > 0 || minutes > 0 || (seconds ?? 0) > 0 || !note.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                if book.isAudio { audioPlace } else { printPlace }
                Section {
                    Stepper("\(book.isAudio ? "Listened" : "Time"): \(minutes) min",
                            value: Binding(get: { minutes }, set: { minutes = $0; timeEdited = true }),
                            in: 0...1440, step: timeStep)
                    if minutes > 0, added > 0, !book.isAudio {
                        LabeledContent("Pace", value: (added * 60 / minutes).of("page") + " an hour")
                    }
                    DatePicker("When", selection: Binding(get: { date }, set: { date = $0; dateEdited = true }), in: ...Date())
                }
                Section { NoteFields(note: $note, isQuote: $isQuote, page: $quotePage, hasPages: !book.isAudio) }
            }
            .navigationTitle(question)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CancelButton(hasChanges: hasChanges) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }.disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(hasChanges)
        .alert(question, isPresented: $isTyping) {
            if book.isAudio {
                TextField("Hours", value: $typed, format: .number.grouping(.never)).keyboardType(.numberPad)
                TextField("Minutes", value: $typedMinutes, format: .number.grouping(.never)).keyboardType(.numberPad)
            } else {
                TextField(byPercent ? "Percent" : "Page", value: $typed, format: .number.grouping(.never)).keyboardType(.numberPad)
            }
            Button("Set", action: useTyped)
            Button("Cancel", role: .cancel) {}
        } message: {
            if book.isAudio { Text("From \(book.audioPosition.hoursMinutes) on, as hours and minutes.") }
            else if byPercent { Text("From \(Percent.of(book.currentPage, book.totalPages))% on. To go back, edit the book.") }
            else { Text("From page \(book.currentPage) on. To go back, edit the book.") }
        }
        .alert("How many pages does it have?", isPresented: $isAskingPages) {
            TextField("Pages", value: $typed, format: .number.grouping(.never)).keyboardType(.numberPad)
            Button("Set") {
                if let typed, typed > 0 {
                    book.totalPages = min(20_000, max(typed, page))
                    _ = ReadingActions.save(context)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A percentage is turned into pages, so that your goals add up.") }
        // Logging by hand, the time follows how far you moved.
        .onChange(of: position) {
            if seconds == nil, !timeEdited { minutes = Int((Double(advance) / max(0.5, book.speed) / 60).rounded()) }
        }
    }

    /// Bigger steps for a timer that was left running, so it is quick to correct.
    private var timeStep: Int { minutes > 180 ? 15 : seconds == nil ? 5 : 1 }

    private func useTyped() {
        if book.isAudio {
            guard typed != nil || typedMinutes != nil else { return }
            // Kept small first, as huge numbers would overflow.
            let place = min(999, max(0, typed ?? 0)) * 3600 + min(999, max(0, typedMinutes ?? 0)) * 60
            move(to: place)
        } else if let typed, byPercent {
            page = min(book.lastPage, max(book.currentPage, Percent.page(typed, of: book.totalPages)))
        } else if let typed {
            page = min(book.lastPage, max(book.currentPage, typed))
        }
    }

    private func move(to place: Int) {
        position = min(book.lastPosition, max(book.audioPosition, place))
        positionEdited = true
    }

    /// The big number, which opens a field to type in.
    private func typeable(_ number: some View, _ hint: String) -> some View {
        Button {
            typed = nil
            typedMinutes = nil
            isTyping = true
        } label: { number.contentShape(.rect) }
            .buttonStyle(.plain)
            .accessibilityHint(hint)
    }

    private var printPlace: some View {
        Section {
            VStack(spacing: 14) {
                Picker("Count in", selection: byPercentBinding) {
                    Text("Page").tag(false)
                    Text("Percent").tag(true)
                }
                .pickerStyle(.segmented)
                if byPercent && book.totalPages <= 0 {
                    Text("This book has no page count yet.").foregroundStyle(.secondary)
                    Button("Add its pages") { typed = nil; isAskingPages = true }.buttonStyle(.glassProminent)
                } else if byPercent {
                    percentPlace
                } else {
                    pagePlace
                }
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }

    private func bigNumber(_ value: Int, _ text: String) -> some View {
        Text(text)
            .font(.system(size: 80, weight: .heavy, design: .rounded))
            .contentTransition(.numericText(value: Double(value)))
    }

    private var addedBadge: some View {
        Text("+" + added.of("page"))
            .font(.headline).foregroundStyle(book.color.text)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(book.color.color, in: .capsule)
    }

    @ViewBuilder private var pagePlace: some View {
        typeable(bigNumber(page, "\(page)"), "Type the page")
            .accessibilityIdentifier("page")
        addedBadge
        PageRuler(page: $page, range: book.currentPage...book.lastPage, tint: book.color.color)
        HStack {
            step(-1, "minus"); Spacer()
            Text(book.totalPages > 0 ? "of \(book.totalPages)" : "Tap the number to type it").foregroundStyle(.secondary); Spacer()
            step(1, "plus")
        }
    }

    @ViewBuilder private var percentPlace: some View {
        let percent: Int = Percent.of(page, book.totalPages)
        let from: Int = Percent.of(book.currentPage, book.totalPages)
        typeable(bigNumber(percent, "\(percent)%"), "Type the percentage")
            .accessibilityIdentifier("percent")
        addedBadge
        if from < 100 {
            Slider(value: percentBinding, in: Double(from)...100, step: 1)
                .tint(book.color.color)
                .accessibilityLabel("Percent")
        }
        HStack {
            percentStep(-1, "minus"); Spacer()
            Text("page \(page) of \(book.totalPages)").foregroundStyle(.secondary); Spacer()
            percentStep(1, "plus")
        }
    }

    private var percentBinding: Binding<Double> {
        Binding(get: { Double(Percent.of(page, book.totalPages)) }, set: { (value: Double) in move(toPercent: Int(value.rounded())) })
    }

    private func move(toPercent percent: Int) {
        page = min(book.lastPage, max(book.currentPage, Percent.page(percent, of: book.totalPages)))
    }

    private func percentStep(_ change: Int, _ symbol: String) -> some View {
        Button {
            let before = page
            move(toPercent: Percent.of(page, book.totalPages) + change)
            // A short book has less than one page in a percent.
            if page == before { page = min(book.lastPage, max(book.currentPage, page + change)) }
        } label: { Image(systemName: symbol).font(.headline).frame(width: 44, height: 44) }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(change > 0 ? "One percent more" : "One percent less")
    }

    private var audioPlace: some View {
        Section {
            VStack(spacing: 14) {
                typeable(Text(position.hoursMinutes)
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText(value: Double(position)))
                    .minimumScaleFactor(0.6).lineLimit(1), "Type the time")
                    .accessibilityIdentifier("position")
                Text("+\(advance.hoursMinutes) at \(book.speed.formatted())×")
                    .font(.headline).foregroundStyle(book.color.text)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(book.color.color, in: .capsule)
                if book.audioLength > book.audioPosition {
                    Slider(value: Binding(get: { Double(position) }, set: { move(to: Int($0)) }),
                           in: Double(book.audioPosition)...Double(book.audioLength))
                        .tint(book.color.color)
                        .accessibilityLabel("Position")
                        .accessibilityValue(position.hoursMinutes)
                }
                HStack {
                    nudge(-60, "minus"); Spacer()
                    Text(book.audioLength > 0 ? "of \(book.audioLength.hoursMinutes)" : "Tap the time to type it").foregroundStyle(.secondary); Spacer()
                    nudge(60, "plus")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }

    private func nudge(_ change: Int, _ symbol: String) -> some View {
        Button {
            move(to: position + change)
        } label: { Image(systemName: symbol).font(.headline).frame(width: 44, height: 44) }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(change > 0 ? "One minute later" : "One minute earlier")
            .accessibilityIdentifier(change > 0 ? "minuteUp" : "minuteDown")
    }

    private func step(_ change: Int, _ symbol: String) -> some View {
        Button {
            page = min(book.lastPage, max(book.currentPage, page + change))
        } label: { Image(systemName: symbol).font(.headline).frame(width: 44, height: 44) }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(change > 0 ? "One page more" : "One page less")
            .accessibilityIdentifier(change > 0 ? "pageUp" : "pageDown")
    }

    private func save() {
        // Keep the session's exact seconds unless the minutes were changed.
        let original = Int((Double(seconds ?? 0) / 60).rounded())
        let time = minutes == original ? (seconds ?? 0) : minutes * 60
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let isQuote = isQuote && !note.isEmpty
        let quotePage = isQuote ? min(20_000, max(0, quotePage ?? 0)) : 0
        // A session past midnight counts for both days, unless you say when it was yourself.
        let parts = seconds == nil || dateEdited || time != seconds ? [] : session.state?.parts(at: Date()) ?? []
        let log: @MainActor () -> ReadingEntry? = {
            parts.count > 1
                ? ReadingActions.log(parts, in: context, settings: settings, book: book, pages: added, audioAdvance: advance,
                                     note: note, isQuote: isQuote, quotePage: quotePage)
                : ReadingActions.log(in: context, settings: settings, book: book, pages: added, seconds: time, audioAdvance: advance,
                                     note: note, isQuote: isQuote, quotePage: quotePage, date: dateEdited ? date : parts.first?.date ?? Date())
        }
        // Nothing is lost if it couldn't be saved: the form and the session stay.
        guard let entry = seconds == nil ? log() : session.finish(log) else { return }
        onSave(entry.finishedBook ? book : nil)
        dismiss()
    }
}

private extension Book {
    /// How far you can go. An imported book may not know its length yet.
    var lastPage: Int { totalPages > 0 ? max(currentPage, totalPages) : currentPage + 2000 }
    var lastPosition: Int { audioLength > 0 ? max(audioPosition, audioLength) : audioPosition + 100 * 3600 }
}

struct PageRuler: View {
    @Binding var page: Int
    let range: ClosedRange<Int>
    var tint: Color
    @State private var position: Int?

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(range, id: \.self) { p in
                        Capsule().fill(p <= page ? tint : Color(.systemGray3))
                            .frame(width: p % 10 == 0 ? 3 : 2, height: p % 10 == 0 ? 40 : 24)
                            .frame(width: 11, height: 40, alignment: .bottom)
                            .overlay(alignment: .bottom) {
                                if p % 10 == 0 {
                                    Text(verbatim: "\(p)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                                        .fixedSize().offset(y: 24)
                                }
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(0, geo.size.width / 2 - 5.5), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .center)
        }
        .frame(height: 70)
        .overlay(alignment: .top) { Capsule().fill(Color.primary).frame(width: 5, height: 46).allowsHitTesting(false) }
        .sensoryFeedback(.selection, trigger: page)
        .onAppear { position = page }
        .onChange(of: position) { if let position, position != page { page = position } }
        .onChange(of: page) { if position != page { withAnimation(.snappy) { position = page } } }
        .accessibilityElement()
        .accessibilityLabel("Page")
        .accessibilityValue("\(page)")
        .accessibilityAdjustableAction { direction in
            page = min(range.upperBound, max(range.lowerBound, page + (direction == .increment ? 1 : -1)))
        }
    }
}
