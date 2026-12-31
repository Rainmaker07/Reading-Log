import SwiftUI
import SwiftData

/// Changes an entry, adds one to a day that has passed, or keeps a note or quote.
struct EntryEditor: View {
    enum Kind: Identifiable {
        case edit(ReadingEntry), add(Date), note(Book)
        var id: String {
            switch self {
            case .edit(let entry): entry.id.uuidString
            case .add: "add"
            case .note: "note"
            }
        }
    }

    private struct Draft: Equatable {
        var bookID: UUID?
        var pages: Int?
        var minutes: Int?
        var date = Date()
        var note = ""
        var isQuote = false
        var quotePage: Int?
        var movesBook = true
    }

    private let kind: Kind
    private let original: Draft

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var confirmDelete = false
    @State private var draft: Draft

    init(_ kind: Kind) {
        self.kind = kind
        var draft = Draft()
        switch kind {
        case .edit(let entry):
            draft.bookID = entry.book?.id
            draft.pages = entry.pages > 0 ? entry.pages : nil
            draft.minutes = entry.seconds >= 60 ? entry.seconds / 60 : nil
            draft.date = entry.date
            draft.note = entry.note
            draft.isQuote = entry.isQuote
            draft.quotePage = entry.quotePage > 0 ? entry.quotePage : nil
        case .add(let day):
            draft.bookID = Store.currentBook(in: Store.container.mainContext, settings: SettingsStore.shared.value)?.id
            let evening = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: day) ?? day
            draft.date = min(evening, Date())
        case .note(let book):
            draft.bookID = book.id
            draft.isQuote = true
        }
        original = draft
        _draft = State(initialValue: draft)
    }

    private var entry: ReadingEntry? { if case .edit(let entry) = kind { entry } else { nil } }
    private var book: Book? { entry?.book ?? books.first { $0.id == draft.bookID } }
    private var isAudio: Bool { entry?.isAudio ?? book?.isAudio ?? false }
    /// Notes on their own have no pages or time to change.
    private var isNote: Bool {
        switch kind {
        case .edit(let entry): !entry.isReading
        case .add: false
        case .note: true
        }
    }
    private var isAdding: Bool { if case .add = kind { true } else { false } }
    /// Reading a finished book has no bookmark to move.
    private var canMove: Bool { isAdding && book?.status == .reading }
    private var pages: Int { min(20_000, max(0, draft.pages ?? 0)) }
    private var minutes: Int { min(1440, max(0, draft.minutes ?? 0)) }
    private var canSave: Bool { isNote ? !draft.note.isEmpty : (!isAudio && pages > 0) || minutes > 0 }

    var body: some View {
        NavigationStack {
            Form {
                if isAdding {
                    Picker("Book", selection: $draft.bookID) {
                        Text("No book").tag(UUID?.none)
                        ForEach(books.filter { $0.status != .wantToRead }) { Text($0.title).tag(Optional($0.id)) }
                    }
                } else if let book {
                    HStack(spacing: 12) {
                        CoverView(book: book, width: 36)
                        Text(book.title).font(.headline)
                    }
                }
                if !isNote {
                    Section {
                        if !isAudio { NumberRow(title: "Pages", value: $draft.pages) }
                        NumberRow(title: isAudio ? "Minutes listened" : "Minutes", value: $draft.minutes)
                        when
                        if canMove { Toggle("Move my bookmark", isOn: $draft.movesBook) }
                    } footer: {
                        if canMove { Text("Turn this off if you already set the place you are up to.") }
                        else if let entry, let book = entry.book, book.isAt(entry) { Text("Your place in the book moves along with a change.") }
                    }
                }
                Section {
                    NoteFields(note: $draft.note, isQuote: $draft.isQuote, page: $draft.quotePage, hasPages: !isAudio)
                }
                if let entry {
                    Button("Delete", role: .destructive) { confirmDelete = true }
                        .confirmationDialog(isNote ? "Delete this note?" : "Delete this entry?", isPresented: $confirmDelete,
                                            titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                dismiss()
                                ReadingActions.deleteAfterClosing { ReadingActions.delete(entry, in: context) }
                            }
                        }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CancelButton(hasChanges: draft != original) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }.disabled(!canSave)
                }
            }
        }
        .interactiveDismissDisabled(draft != original)
    }

    private var title: String {
        switch kind {
        case .edit: isNote ? "Edit note" : "Edit entry"
        case .add(let day): "Add to " + day.formatted(.dateTime.day().month(.wide))
        case .note: "New quote or note"
        }
    }

    @ViewBuilder private var when: some View {
        if case .add(let day) = kind {
            let end = Stats.nextDay(after: day, .current).addingTimeInterval(-1)
            DatePicker("Time", selection: $draft.date, in: Calendar.current.startOfDay(for: day)...max(day, min(end, Date())),
                       displayedComponents: .hourAndMinute)
        } else {
            DatePicker("When", selection: $draft.date, in: ...max(original.date, Date()))
        }
    }

    private func save() {
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let isQuote = draft.isQuote && !note.isEmpty
        let quotePage = isQuote ? min(20_000, max(0, draft.quotePage ?? 0)) : 0
        let isSaved: Bool
        if let entry {
            // The exact seconds stay unless the minutes were changed.
            isSaved = ReadingActions.edit(entry, pages: pages, seconds: draft.minutes == original.minutes ? entry.seconds : minutes * 60,
                                          date: draft.date == original.date ? nil : draft.date, note: note, isQuote: isQuote,
                                          quotePage: quotePage, in: context, settings: settings)
        } else {
            let moves = canMove && draft.movesBook
            let seconds = isNote ? 0 : minutes * 60
            isSaved = ReadingActions.log(in: context, settings: settings, book: book, pages: isNote ? 0 : pages, seconds: seconds,
                                         audioAdvance: moves && isAudio ? Int((Double(seconds) * (book?.speed ?? 1)).rounded()) : 0,
                                         movesBook: moves, note: note, isQuote: isQuote, quotePage: quotePage, date: draft.date) != nil
        }
        if isSaved { dismiss() }
    }
}

/// One line of the log, as shown under a day or a book.
struct EntryRow: View {
    let entry: ReadingEntry
    var showsBook = true

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(entry.info.color.color).frame(width: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text(showsBook ? entry.book?.title ?? "No book" : entry.date.formatted(.dateTime.weekday().day().month().year()))
                    .font(.headline)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
                if !entry.note.isEmpty { Text(entry.noteText).font(.callout).italic(entry.isQuote) }
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        var parts = [entry.date.formatted(date: .omitted, time: .shortened)]
        if entry.pages > 0 { parts.append(entry.pages.of("page")) }
        if entry.seconds >= 60 { parts.append("\(entry.seconds / 60) min\(entry.isAudio ? " listened" : "")") }
        return parts.joined(separator: ", ")
    }
}

extension ReadingEntry {
    /// The note, in quotation marks if it is from the book.
    var noteText: String {
        guard isQuote else { return note }
        return "“\(note)”" + (quotePage > 0 ? " (page \(quotePage))" : "")
    }
}
