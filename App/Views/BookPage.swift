import SwiftUI
import SwiftData

/// Everything about one book: how far you are, what you thought of it and when you read it.
struct BookPage: View {
    let book: Book

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isLogging = false
    @State private var isReviewing = false
    @State private var editing: EntryEditor.Kind?
    @State private var showsAll = false
    @State private var finished: Book?
    @State private var justFinished: Book?
    /// Follows your finger, and is saved when you stop.
    @State private var rating: Double

    init(book: Book) {
        self.book = book
        _rating = State(initialValue: book.rating)
    }

    var body: some View {
        let entries = book.entries.sorted { $0.date > $1.date }
        let notes = entries.filter { !$0.note.isEmpty }
        let history = entries.filter(\.isReading)
        NavigationStack {
            List {
                header.listRowBackground(Color.clear).listRowSeparator(.hidden)
                Section("Your thoughts") {
                    VStack(spacing: 4) {
                        StarRating(rating: $rating)
                        Text("Tap a star again for a half.").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    Button { isReviewing = true } label: {
                        Text(book.review.isEmpty ? "Write a review" : book.review)
                            .foregroundStyle(book.review.isEmpty ? Color.accentColor : .primary)
                    }
                }
                Section("Quotes and notes") {
                    ForEach(notes) { entry in
                        Button { editing = .edit(entry) } label: { Text(entry.noteText).italic(entry.isQuote).foregroundStyle(Color.primary) }
                    }
                    Button("Add a quote or note", systemImage: "plus") { editing = .note(book) }
                }
                if !book.finishes.isEmpty || book.status == .finished {
                    Section("Finished") {
                        ForEach(book.finishes.reversed(), id: \.self) { Text($0, format: .dateTime.day().month(.wide).year()) }
                        if book.status == .finished, book.finishedAt == nil {
                            Button("Add the date you finished it") { isEditing = true }
                        }
                    }
                }
                if !history.isEmpty {
                    Section("History") {
                        ForEach(showsAll ? history : Array(history.prefix(5))) { entry in
                            Button { editing = .edit(entry) } label: { EntryRow(entry: entry, showsBook: false) }.buttonStyle(.plain)
                        }
                        if history.count > 5, !showsAll { Button("Show all \(history.count)") { showsAll = true } }
                    }
                }
            }
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Edit") { isEditing = true } }
            }
            .task(id: rating) {
                guard rating != book.rating else { return }
                try? await Task.sleep(for: .seconds(0.4))
                if !Task.isCancelled { saveRating() }
            }
            .onDisappear(perform: saveRating)
        }
        .sheet(isPresented: $isEditing) { BookEditor(book: book, onDelete: { dismiss() }).closesForSession() }
        .sheet(isPresented: $isLogging, onDismiss: { finished = justFinished; justFinished = nil }) {
            LogSheet(book: book, seconds: nil) { justFinished = $0 }.closesForSession()
        }
        // The stars are right here, so there is nothing more to offer.
        .finishedAlert($finished, rate: nil)
        .sheet(isPresented: $isReviewing) { ReviewEditor(book: book).closesForSession() }
        .sheet(item: $editing) { EntryEditor($0).closesForSession() }
    }

    private var header: some View {
        VStack(spacing: 14) {
            CoverView(book: book, width: 130)
            VStack(spacing: 2) {
                Text(book.title).font(.title2.bold()).multilineTextAlignment(.center)
                Text(book.author).foregroundStyle(.secondary)
            }
            switch book.status {
            case .reading:
                VStack(spacing: 8) {
                    ProgressLine(value: book.progress, color: book.color.color)
                    Text(book.placeText).font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 24)
                HStack(spacing: 10) {
                    Button("Log reading") { isLogging = true }.buttonStyle(.glassProminent)
                    if settings.value.currentBookID != book.id {
                        Button("Show on Today") { settings.value.currentBookID = book.id }.buttonStyle(.glass)
                    }
                }
                Button("Stop reading it", systemImage: "bookmark.slash") {
                    book.stop()
                    _ = ReadingActions.save(context)
                }
                .buttonStyle(.plain).font(.subheadline).foregroundStyle(.secondary)
            case .wantToRead:
                Button("Start reading") { begin { book.status = .reading } }.buttonStyle(.glassProminent)
            case .finished:
                Button("Read again", systemImage: "arrow.counterclockwise") { begin { book.readAgain() } }.buttonStyle(.glass)
            case .stopped:
                Text("Didn't finish · \(book.placeText)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Button("Pick it up again") { begin { book.status = .reading } }.buttonStyle(.glass)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func begin(_ change: () -> Void) {
        change()
        if ReadingActions.save(context) { settings.value.currentBookID = book.id }
    }

    private func saveRating() {
        // The book may be on its way out.
        guard book.modelContext != nil, !book.isDeleted, rating != book.rating else { return }
        book.rating = rating
        if !ReadingActions.save(context) { rating = book.rating }
    }
}

private struct ReviewEditor: View {
    let book: Book
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(book: Book) {
        self.book = book
        _text = State(initialValue: book.review)
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .focused($isFocused)
                .padding(.horizontal, 16)
                .accessibilityLabel("Review")
                .navigationTitle("Review")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CancelButton(hasChanges: text != book.review) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", systemImage: "checkmark") {
                            book.review = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            if ReadingActions.save(context) { dismiss() }
                        }
                    }
                }
                .onAppear { isFocused = true }
        }
        .interactiveDismissDisabled(text != book.review)
    }
}
