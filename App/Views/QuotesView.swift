import SwiftUI
import SwiftData

/// Every quote and note you kept, newest first.
struct QuotesView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<ReadingEntry> { $0.note != "" }, sort: \.date, order: .reverse) private var notes: [ReadingEntry]
    @State private var text = ""
    @State private var editing: EntryEditor.Kind?

    private var shown: [ReadingEntry] {
        text.isEmpty ? notes : notes.filter {
            $0.note.localizedCaseInsensitiveContains(text) || $0.book?.title.localizedCaseInsensitiveContains(text) == true
        }
    }

    var body: some View {
        NavigationStack {
            List(shown) { entry in
                HStack(alignment: .top) {
                    Button { editing = .edit(entry) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.isQuote ? "“\(entry.note)”" : entry.note).font(.system(.body, design: entry.isQuote ? .serif : .default))
                            Text(source(entry)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    ShareLink(item: "\(entry.isQuote ? "“\(entry.note)”" : entry.note)\n\(source(entry))")
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            .overlay {
                if notes.isEmpty {
                    ContentUnavailableView("No quotes yet", systemImage: "quote.opening",
                                           description: Text("Add one from a book's page, or when you log your reading."))
                } else if shown.isEmpty { ContentUnavailableView.search(text: text) }
            }
            .searchable(text: $text)
            .navigationTitle("Quotes and notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .sheet(item: $editing) { EntryEditor($0).closesForSession() }
    }

    private func source(_ entry: ReadingEntry) -> String {
        guard let book = entry.book else { return entry.date.formatted(.dateTime.day().month().year()) }
        let page = entry.quotePage > 0 ? ", page \(entry.quotePage)" : ""
        return book.author.isEmpty ? book.title + page : "\(book.title), \(book.author)" + page
    }
}
