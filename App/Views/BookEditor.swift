import SwiftUI
import SwiftData

struct BookDraft: Identifiable {
    var id = UUID()
    var title = ""
    var author = ""
    var totalPages: Int?
    var currentPage: Int?
    var color = CoverColor.tomato
    var format = BookFormat.print
    var hours: Int?
    var minutes: Int?
    var placeHours: Int?
    var placeMinutes: Int?
    var speed = 1.0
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
        format = book.format
        speed = book.speed
        if book.audioLength > 0 {
            hours = book.audioLength / 3600
            minutes = book.audioLength / 60 % 60
        }
        placeHours = book.audioPosition / 3600
        placeMinutes = book.audioPosition / 60 % 60
        hasTarget = book.targetDate != nil
        if let date = book.targetDate { target = date }
    }

    // Typed numbers are kept to a sensible size, since huge ones would overflow.
    private static func seconds(_ hours: Int?, _ minutes: Int?) -> Int {
        min(999, max(0, hours ?? 0)) * 3600 + min(999, max(0, minutes ?? 0)) * 60
    }
    var pageCount: Int { min(20_000, max(0, totalPages ?? 0)) }
    var page: Int { min(pageCount, max(0, currentPage ?? 0)) }
    var audioLength: Int { Self.seconds(hours, minutes) }
    var audioPosition: Int { min(audioLength, Self.seconds(placeHours, placeMinutes)) }
    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && (format == .audio ? audioLength > 0 : pageCount > 0)
    }
}

extension BookDraft {
    /// Writes the draft to the book, or to a new one.
    @MainActor @discardableResult
    func save(to book: Book?, in context: ModelContext, settings: SettingsStore) -> Book {
        let target = book ?? Book(title: "", author: "", totalPages: 0, color: color)
        if book == nil { context.insert(target) }
        let wasFinished = target.status == .finished
        let wasReading = book != nil && target.status == .reading
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.author = author
        target.totalPages = pageCount
        target.color = color
        target.coverData = coverData
        target.format = format
        target.audioLength = format == .audio ? audioLength : 0
        target.speed = speed
        target.status = status
        switch status {
        case .finished:
            target.currentPage = target.totalPages
            target.audioPosition = target.audioLength
            if !wasFinished { target.finishedAt = Date() }
        case .reading:
            target.currentPage = page
            // The fields only hold whole minutes, so leave the exact place alone unless they changed.
            if target.audioPosition / 60 != audioPosition / 60 { target.audioPosition = audioPosition }
            target.finishedAt = nil
            // Nothing is left to log at the end, so it belongs on the shelf.
            if target.progress >= 1 {
                target.status = .finished
                target.finishedAt = Date()
            }
        case .wantToRead:
            target.finishedAt = nil
        }
        target.targetDate = hasTarget && target.status == .reading ? self.target : nil
        // Starting a book makes it the one the quick buttons add to.
        if !wasReading, target.status == .reading { settings.value.currentBookID = target.id }
        ReadingActions.save(context)
        return target
    }
}

struct BookEditor: View {
    private static let speeds: [Double] = [0.8, 1, 1.1, 1.2, 1.25, 1.3, 1.4, 1.5, 1.75, 2, 2.5, 3]
    private let book: Book?
    private let onAdded: () -> Void

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: BookDraft
    @State private var confirmDelete = false
    @State private var pickedColor = false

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
                    Picker("Format", selection: $draft.format) {
                        ForEach(BookFormat.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if draft.format == .audio {
                        duration("Length", $draft.hours, $draft.minutes)
                        Picker("Playback speed", selection: $draft.speed) {
                            ForEach(Self.speeds, id: \.self) { Text("\($0.formatted())×").tag($0) }
                        }
                    } else {
                        LabeledContent("Pages") {
                            TextField("Needed", value: $draft.totalPages, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        }
                    }
                }
                Section {
                    Picker("Shelf", selection: $draft.status) {
                        ForEach(BookStatus.allCases) { Text($0.title).tag($0) }
                    }
                    if draft.status == .reading {
                        if draft.format == .audio {
                            duration("Listened so far", $draft.placeHours, $draft.placeMinutes)
                        } else {
                            LabeledContent("Current page") {
                                TextField("0", value: $draft.currentPage, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            }
                        }
                        Toggle("Finish by a date", isOn: $draft.hasTarget)
                        if draft.hasTarget {
                            DatePicker("Date", selection: $draft.target, displayedComponents: .date)
                            Text(dailyNeed)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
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
            } message: { Text("What you logged stays in your journey.") }
            .task { await loadCover() }
            .onChange(of: draft.status) { _, new in
                // Taking a finished book off the shelf means reading it again.
                guard new == .reading, book?.status == .finished else { return }
                draft.currentPage = 0
                draft.placeHours = 0
                draft.placeMinutes = 0
            }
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
        guard draft.coverData == nil, let found = draft.found, let data = await OpenLibrary.cover(for: found) else { return }
        draft.coverData = data
        if !pickedColor, let color = OpenLibrary.color(of: data) { draft.color = color }
    }

    private func save() {
        let target = draft.save(to: book, in: context, settings: settings)
        // Saved before the cover arrived, so let it follow.
        if book == nil, draft.coverData == nil, let found = draft.found {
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
        ReadingActions.delete(book, in: context)
    }
}
