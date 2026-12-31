import SwiftUI
import SwiftData

struct LibraryView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var showAdd = false
    @State private var editing: Book?
    @State private var showQuotes = false
    @State private var showData = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if books.isEmpty {
                        ContentUnavailableView {
                            Label("No books yet", systemImage: "books.vertical")
                        } description: { Text("Search, scan a barcode, or bring them over from Goodreads or StoryGraph.") } actions: {
                            Button("Add a book") { showAdd = true }.buttonStyle(.glassProminent)
                            Button("Import books") { showData = true }.buttonStyle(.glass)
                        }
                    }
                    ForEach(BookStatus.allCases) { status in
                        let onShelf = shelf(status)
                        if !onShelf.isEmpty { row(status.title, onShelf) }
                    }
                    Card { CompanionGrid() }.padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Library")
            .toolbar {
                Menu("More", systemImage: "ellipsis") {
                    Button("Quotes and notes", systemImage: "quote.opening") { showQuotes = true }
                    Button("Import and backup", systemImage: "arrow.up.arrow.down") { showData = true }
                    Button("Settings", systemImage: "gearshape") { showSettings = true }
                }
                Button("Add a book", systemImage: "plus") { showAdd = true }
            }
            .sheet(isPresented: $showAdd) { NavigationStack { BookSearchView() }.closesForSession() }
            .sheet(item: $editing) { BookPage(book: $0).closesForSession() }
            .sheet(isPresented: $showQuotes) { QuotesView().closesForSession() }
            .sheet(isPresented: $showData) { DataView().closesForSession() }
            .sheet(isPresented: $showSettings) { SettingsView().closesForSession() }
        }
    }

    private func shelf(_ status: BookStatus) -> [Book] {
        let found = books.filter { $0.status == status }
        guard status == .finished else { return found }
        return found.sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
    }

    private func row(_ title: String, _ shelf: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold()).padding(.horizontal, 20)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(shelf) { book in
                        Button { editing = book } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                // Square and tall covers stand on the same line.
                                CoverView(book: book, width: 112).frame(height: 168, alignment: .bottom)
                                Text(book.status == .reading ? "\(Int(book.progress * 100))%" : book.title)
                                    .font(.subheadline.weight(.semibold)).lineLimit(1).frame(width: 112, alignment: .leading)
                                if book.rating > 0 { Stars(rating: book.rating, size: 13) }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(book.title), \(book.author)")
                        .accessibilityAddTraits(.isButton)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
            }
        }
    }
}
