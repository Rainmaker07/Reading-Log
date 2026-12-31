import SwiftUI
import SwiftData

struct BookEditor: View {
    private static let speeds: [Double] = [0.8, 1, 1.1, 1.2, 1.25, 1.3, 1.4, 1.5, 1.75, 2, 2.5, 3]
    private let book: Book?
    private let onAdded: () -> Void
    private let onDelete: () -> Void

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: BookDraft
    @State private var confirmDelete = false
    @State private var pickedColor = false
    @State private var isPickingCover = false
    @State private var hasOwnCover = false
    /// What the form started with, to know whether there is anything to lose.
    @State private var original: BookDraft

    init(book: Book, onDelete: @escaping () -> Void) {
        self.book = book
        self.onDelete = onDelete
        onAdded = {}
        let draft = BookDraft(book)
        _draft = State(initialValue: draft)
        _original = State(initialValue: draft)
    }

    init(draft: BookDraft, onAdded: @escaping () -> Void) {
        book = nil
        self.onAdded = onAdded
        onDelete = {}
        _draft = State(initialValue: draft)
        _original = State(initialValue: draft)
    }

    /// A new book wears the colours of the Today screen, like the sheet it comes from.
    private var theme: Companion.Theme? { book == nil ? settings.value.companion.theme : nil }

    var body: some View {
        NavigationStack {
            Form {
                VStack(spacing: 12) {
                    CoverView(title: draft.title, author: draft.author, color: draft.color, data: draft.coverData, width: 120,
                              isAudio: draft.format == .audio)
                    Button("Change cover") { isPickingCover = true }.font(.subheadline.bold()).buttonStyle(.glass)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                Group { fields }.listRowBackground(theme?.rowColor)
            }
            .modifier(TextColor(color: theme?.lowerText))
            .scrollContentBackground(theme == nil ? .automatic : .hidden)
            .background { theme?.backdrop.ignoresSafeArea() }
            .navigationTitle(book == nil ? "New book" : "Edit book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CancelButton(hasChanges: draft != original) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }.disabled(!draft.isValid)
                }
            }
            .confirmationDialog("Delete this book?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { delete() }
            } message: { Text("What you logged stays in your journey.") }
            .task { await loadCover() }
        }
        .preferredColorScheme(theme.map { $0.isLowerDark ? .dark : .light })
        .interactiveDismissDisabled(draft != original)
        .sheet(isPresented: $isPickingCover) {
            CoverPicker(title: draft.title, author: draft.author, hasCover: draft.coverData != nil) { data in
                draft.coverData = data
                // The catalogue's cover must not come back over your own choice.
                hasOwnCover = true
                if book == nil, !pickedColor, let data, let color = OpenLibrary.color(of: data) { draft.color = color }
            }
            .closesForSession()
        }
    }

    @ViewBuilder private var fields: some View {
        Section {
            TextField("Title", text: $draft.title)
            TextField("Author", text: $draft.author)
            Picker("Format", selection: $draft.format) {
                ForEach(BookFormat.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Genre", selection: $draft.genre) {
                Text("None").tag(Genre?.none)
                ForEach(Genre.allCases) { Text($0.title).tag(Genre?.some($0)) }
            }
            if draft.format == .audio {
                duration("Length", $draft.hours, $draft.minutes)
                Picker("Playback speed", selection: $draft.speed) {
                    ForEach(Self.speeds, id: \.self) { Text("\($0.formatted())×").tag($0) }
                }
            } else {
                NumberRow(title: "Pages", prompt: draft.status == .reading ? "Needed" : "Optional", value: $draft.totalPages)
            }
        }
        Section {
            Picker("Shelf", selection: Binding(get: { draft.status }, set: { draft.move(to: $0) })) {
                ForEach(BookStatus.allCases) { Text($0.title).tag($0) }
            }
            if draft.status == .reading || draft.status == .stopped {
                if draft.format == .audio {
                    duration("Listened so far", $draft.placeHours, $draft.placeMinutes)
                } else {
                    NumberRow(title: "Current page", value: $draft.currentPage)
                }
                if draft.status == .reading { Toggle("Finish by a date", isOn: $draft.hasTarget) }
                if draft.status == .reading, draft.hasTarget {
                    DatePicker("Date", selection: $draft.target, displayedComponents: .date)
                    Text(dailyNeed)
                        .foregroundStyle(.secondary)
                }
            }
            if draft.status == .finished {
                Toggle("I know when I finished it", isOn: $draft.knowsFinish)
                if draft.knowsFinish {
                    DatePicker("Finished on", selection: $draft.finishedAt, in: ...max(Date(), original.finishedAt), displayedComponents: .date)
                }
            }
        }
        Section {
            ForEach($draft.pastReads) { $read in
                DatePicker("Also finished on", selection: $read.date, in: ...max(Date(), read.date), displayedComponents: .date)
            }
            .onDelete { draft.pastReads.remove(atOffsets: $0) }
            Button("Add an earlier read", systemImage: "plus") {
                let first = draft.pastReads.map(\.date).min() ?? Date()
                draft.pastReads.append(.init(date: Calendar.current.date(byAdding: .year, value: -1, to: first) ?? first))
            }
        } footer: { if !draft.pastReads.isEmpty { Text("Every read counts for the year you finished it. Swipe to remove one.") } }
        Section("Colour in your pictures") {
            HStack {
                ForEach(CoverColor.allCases) { c in
                    Button { draft.color = c; pickedColor = true } label: {
                        Circle().fill(c.color).frame(maxWidth: .infinity, minHeight: 32)
                            .overlay { if draft.color == c { Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(c.text) } }
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(c.name)
                    .accessibilityAddTraits(draft.color == c ? .isSelected : [])
                }
            }
        }
        if book != nil {
            Button("Delete book", role: .destructive) { confirmDelete = true }
        }
    }

    private var dailyNeed: String {
        let audio = draft.format == .audio
        let left = audio ? Int((Double(draft.audioLength - draft.audioPosition) / draft.speed / 60).rounded(.up))
                         : draft.pageCount - draft.page
        let need = Stats.pagesPerDay(left: left, until: draft.target, today: Date(), calendar: .current)
        return need.of(audio ? "minute" : "page") + " a day"
    }

    private func duration(_ title: String, _ hours: Binding<Int?>, _ minutes: Binding<Int?>) -> some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                TextField("0", value: hours, format: .number.grouping(.never))
                    .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 52)
                    .accessibilityLabel("\(title), hours")
                Text("h").foregroundStyle(.secondary)
                TextField("0", value: minutes, format: .number.grouping(.never))
                    .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 40)
                    .accessibilityLabel("\(title), minutes")
                Text("m").foregroundStyle(.secondary)
            }
        }
    }

    private func loadCover() async {
        guard draft.coverData == nil, let found = draft.found, let data = await OpenLibrary.cover(for: found), !hasOwnCover else { return }
        // Nothing you typed, so nothing to lose either.
        draft.coverData = data
        original.coverData = data
        if !pickedColor, let color = OpenLibrary.color(of: data) {
            draft.color = color
            original.color = color
        }
    }

    private func save() {
        guard let target = draft.save(to: book, in: context, settings: settings) else { return }
        // Saved before the cover arrived, so let it follow.
        if book == nil, draft.coverData == nil, !hasOwnCover, let found = draft.found {
            Task {
                guard let data = await OpenLibrary.cover(for: found), target.modelContext != nil else { return }
                target.coverData = data
                ReadingActions.save(context)
            }
        }
        dismiss()
        if book == nil { onAdded() }
    }

    private func delete() {
        guard let book else { return }
        if session.state?.bookID == book.id { session.end() }
        dismiss()
        onDelete()
        ReadingActions.deleteAfterClosing { ReadingActions.delete(book, in: context) }
    }
}

/// Colours the text only when there is a colour, so destructive and tinted buttons keep theirs.
private struct TextColor: ViewModifier {
    let color: Color?

    @ViewBuilder func body(content: Content) -> some View {
        if let color { content.foregroundStyle(color) } else { content }
    }
}
