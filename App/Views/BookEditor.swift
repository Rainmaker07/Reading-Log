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

    var audioLength: Int { (hours ?? 0) * 3600 + (minutes ?? 0) * 60 }
    var audioPosition: Int { min(audioLength, (placeHours ?? 0) * 3600 + (placeMinutes ?? 0) * 60) }
    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && (format == .audio ? audioLength > 0 : (totalPages ?? 0) > 0)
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
            } message: { Text("What you logged stays in your journey.") }
            .task { await loadCover() }
        }
    }

    private var dailyNeed: String {
        let audio = draft.format == .audio
        let left = audio ? Int((Double(draft.audioLength - draft.audioPosition) / draft.speed / 60).rounded(.up))
                         : max(0, (draft.totalPages ?? 0) - (draft.currentPage ?? 0))
        let need = Stats.pagesPerDay(left: left, until: draft.target, today: Date(), calendar: .current)
        return "\(need) \(audio ? "minutes" : "pages") a day"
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
        target.format = draft.format
        target.audioLength = draft.format == .audio ? draft.audioLength : 0
        target.speed = draft.speed
        target.status = draft.status
        switch draft.status {
        case .finished:
            target.currentPage = target.totalPages
            target.audioPosition = target.audioLength
            if !wasFinished { target.finishedAt = Date() }
        case .reading:
            target.currentPage = min(max(0, draft.currentPage ?? 0), target.totalPages)
            // The fields only hold whole minutes, so leave the exact place alone unless they changed.
            if target.audioPosition / 60 != draft.audioPosition / 60 { target.audioPosition = draft.audioPosition }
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
