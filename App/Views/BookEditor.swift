import SwiftUI
import SwiftData

struct BookDraft: Identifiable {
    var id = UUID()
    var title = ""
    var author = ""
    var totalPages: Int?
    var currentPage: Int?
    var color = CoverColor.tomato
    var coverData: Data?
    var status = BookStatus.reading
    var hasTarget = false
    var target = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    var found: FoundBook?

    init(title: String = "") {
        self.title = title
        color = CoverColor.allCases.randomElement() ?? .tomato
    }

    init(_ found: FoundBook) {
        title = found.title
        author = found.author
        totalPages = found.pages > 0 ? found.pages : nil
        self.found = found
        color = CoverColor.allCases.randomElement() ?? .tomato
    }

    init(_ book: Book) {
        title = book.title
        author = book.author
        totalPages = book.totalPages
        currentPage = book.currentPage
        color = book.color
        coverData = book.coverData
        status = book.status
        hasTarget = book.targetDate != nil
        if let date = book.targetDate { target = date }
    }

    var isValid: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty && (totalPages ?? 0) > 0 }
}

struct BookEditor: View {
    private let book: Book?
    private let onAdded: () -> Void

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: BookDraft
    @State private var confirmDelete = false

    init(book: Book) {
        self.book = book
        onAdded = {}
        _draft = State(initialValue: BookDraft(book))
    }

    init(draft: BookDraft, onAdded: @escaping () -> Void) {
        book = nil
        self.onAdded = onAdded
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                CoverView(title: draft.title, author: draft.author, color: draft.color, data: draft.coverData, width: 120)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                Section {
                    TextField("Title", text: $draft.title)
                    TextField("Author", text: $draft.author)
                    LabeledContent("Pages") {
                        TextField("Needed", value: $draft.totalPages, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                }
                Section {
                    Picker("Shelf", selection: $draft.status) {
                        ForEach(BookStatus.allCases) { Text($0.title).tag($0) }
                    }
                    if draft.status == .reading {
                        LabeledContent("Current page") {
                            TextField("0", value: $draft.currentPage, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        }
                        Toggle("Finish by a date", isOn: $draft.hasTarget)
                        if draft.hasTarget {
                            DatePicker("Date", selection: $draft.target, displayedComponents: .date)
                            Text("\(Stats.pagesPerDay(left: max(0, (draft.totalPages ?? 0) - (draft.currentPage ?? 0)), until: draft.target, today: Date(), calendar: .current)) pages a day")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Colour in your pictures") {
                    HStack {
                        ForEach(CoverColor.allCases) { c in
                            Button { draft.color = c } label: {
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
            .navigationTitle(book == nil ? "New book" : "Edit book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }.disabled(!draft.isValid)
                }
            }
            .confirmationDialog("Delete this book?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { delete() }
            } message: { Text("The pages you logged stay in your journey.") }
            .task { await loadCover() }
        }
    }

    private func loadCover() async {
        guard draft.coverData == nil, let found = draft.found, let data = await OpenLibrary.cover(for: found) else { return }
        draft.coverData = data
        if let color = OpenLibrary.color(of: data) { draft.color = color }
    }

    private func save() {
        let target = book ?? Book(title: "", author: "", totalPages: 0, color: draft.color)
        if book == nil { context.insert(target) }
        let wasFinished = target.status == .finished
        target.title = draft.title.trimmingCharacters(in: .whitespaces)
        target.author = draft.author
        target.totalPages = draft.totalPages ?? 0
        target.color = draft.color
        target.coverData = draft.coverData
        target.status = draft.status
        switch draft.status {
        case .finished:
            target.currentPage = target.totalPages
            if !wasFinished { target.finishedAt = Date() }
        case .reading:
            target.currentPage = min(max(0, draft.currentPage ?? 0), target.totalPages)
            target.finishedAt = nil
        case .wantToRead:
            target.finishedAt = nil
        }
        target.targetDate = draft.hasTarget && draft.status == .reading ? draft.target : nil
        if book == nil, draft.status == .reading { settings.value.currentBookID = target.id }
        ReadingActions.save(context)
        dismiss()
        if book == nil { onAdded() }
    }

    private func delete() {
        guard let book else { return }
        if session.state?.bookID == book.id { session.end() }
        dismiss()
        context.delete(book)
        ReadingActions.save(context)
    }
}
