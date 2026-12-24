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
    @State private var note = ""
    @State private var date = Date()
    @State private var dateEdited = false

    init(book: Book, seconds: Int?, onSave: @escaping (Book?) -> Void) {
        self.book = book
        self.seconds = seconds
        self.onSave = onSave
        _page = State(initialValue: book.currentPage)
        _minutes = State(initialValue: Int((Double(seconds ?? 0) / 60).rounded()))
        let heard = Int(Double(seconds ?? 0) * book.speed)
        _position = State(initialValue: min(max(book.audioLength, book.audioPosition), book.audioPosition + heard))
    }

    private var added: Int { max(0, page - book.currentPage) }
    private var advance: Int { max(0, position - book.audioPosition) }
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
                    TextField("Note or quote", text: $note, axis: .vertical).lineLimit(1...4)
                }
            }
            .navigationTitle(book.isAudio ? "Where are you up to?" : "What page are you on?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }.disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
        // Logging by hand, the time follows how far you moved.
        .onChange(of: position) {
            if seconds == nil, !timeEdited { minutes = Int((Double(advance) / max(0.5, book.speed) / 60).rounded()) }
        }
    }

    /// Bigger steps for a timer that was left running, so it is quick to correct.
    private var timeStep: Int { minutes > 180 ? 15 : seconds == nil ? 5 : 1 }

    private var printPlace: some View {
        Section {
            VStack(spacing: 14) {
                Text(page, format: .number.grouping(.never))
                    .font(.system(size: 80, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText(value: Double(page)))
                    .accessibilityIdentifier("page")
                Text("+" + added.of("page"))
                    .font(.headline).foregroundStyle(book.color.text)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(book.color.color, in: .capsule)
                PageRuler(page: $page, range: book.currentPage...max(book.currentPage, book.totalPages), tint: book.color.color)
                HStack {
                    step(-1, "minus"); Spacer()
                    Text("of \(book.totalPages)").foregroundStyle(.secondary); Spacer()
                    step(1, "plus")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }

    private var audioPlace: some View {
        Section {
            VStack(spacing: 14) {
                Text(position.hoursMinutes)
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText(value: Double(position)))
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .accessibilityIdentifier("position")
                Text("+\(advance.hoursMinutes) at \(book.speed.formatted())×")
                    .font(.headline).foregroundStyle(book.color.text)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(book.color.color, in: .capsule)
                if book.audioLength > book.audioPosition {
                    Slider(value: Binding(get: { Double(position) }, set: { position = Int($0) }),
                           in: Double(book.audioPosition)...Double(book.audioLength))
                        .tint(book.color.color)
                        .accessibilityLabel("Position")
                        .accessibilityValue(position.hoursMinutes)
                }
                HStack {
                    nudge(-60, "minus"); Spacer()
                    Text("of \(book.audioLength.hoursMinutes)").foregroundStyle(.secondary); Spacer()
                    nudge(60, "plus")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }

    private func nudge(_ change: Int, _ symbol: String) -> some View {
        Button {
            position = min(max(book.audioPosition, book.audioLength), max(book.audioPosition, position + change))
        } label: { Image(systemName: symbol).font(.headline).frame(width: 44, height: 44) }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(change > 0 ? "One minute later" : "One minute earlier")
            .accessibilityIdentifier(change > 0 ? "minuteUp" : "minuteDown")
    }

    private func step(_ change: Int, _ symbol: String) -> some View {
        Button {
            page = min(max(book.currentPage, book.totalPages), max(book.currentPage, page + change))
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
        let log: @MainActor () -> ReadingEntry? = {
            ReadingActions.log(in: context, settings: settings, book: book, pages: added, seconds: time,
                               audioAdvance: advance, note: note, date: dateEdited ? date : Date())
        }
        let entry = seconds == nil ? log() : session.finish(log)
        onSave(entry?.finishedBook == true ? book : nil)
        dismiss()
    }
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
