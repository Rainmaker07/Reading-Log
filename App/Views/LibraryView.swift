import SwiftUI
import SwiftData

struct LibraryView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var showAdd = false
    @State private var editing: Book?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if books.isEmpty {
                        ContentUnavailableView {
                            Label("No books yet", systemImage: "books.vertical")
                        } description: { Text("Search, scan a barcode or type one in.") } actions: {
                            Button("Add a book") { showAdd = true }.buttonStyle(.glassProminent)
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
            .toolbar { Button("Add a book", systemImage: "plus") { showAdd = true } }
            .sheet(isPresented: $showAdd) { NavigationStack { BookSearchView(isSheet: true) }.closesForSession() }
            .sheet(item: $editing) { BookEditor(book: $0).closesForSession() }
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
                                CoverView(book: book, width: 112)
                                Text(book.status == .reading ? "\(Int(book.progress * 100))%" : book.title)
                                    .font(.subheadline.weight(.semibold)).lineLimit(1).frame(width: 112, alignment: .leading)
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
