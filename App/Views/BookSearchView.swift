import SwiftUI
import SwiftData
import AVFoundation
import VisionKit

struct BookSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var settings: SettingsStore
    @Query(sort: \Book.title) private var books: [Book]
    @State private var text = ""
    @AppStorage(SearchLanguage.key) private var language = SearchLanguage.english
    @State private var search = BookSearch(find: { try await Catalogue.search($0, in: .current) },
                                           listen: { SearchLanguage.current.filter(try await Audible.search($0)) })
    @State private var draft: BookDraft?
    @State private var editing: Book?
    @State private var showScanner = false
    @State private var cameraDenied = false

    /// The sheet wears the colours of the Today screen.
    private var theme: Companion.Theme { settings.value.companion.theme }
    private var quiet: AnyShapeStyle { AnyShapeStyle(theme.lowerText.opacity(0.75)) }
    private var rowColor: Color { theme.rowColor }

    private var mine: [Book] {
        text.isEmpty ? [] : books.filter { $0.title.localizedCaseInsensitiveContains(text) || $0.author.localizedCaseInsensitiveContains(text) }
    }

    var body: some View {
        List {
            Group { rows }.listRowBackground(rowColor)
        }
        .foregroundStyle(theme.lowerText)
        .scrollContentBackground(.hidden)
        .background { theme.backdrop.ignoresSafeArea() }
        .preferredColorScheme(theme.isLowerDark ? .dark : .light)
        .navigationTitle("Add a book")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $text, prompt: "Title, author or ISBN")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
        }
        .task(id: text) { await search.run(text) }
        .onChange(of: language) { Task { await search.again(text) } }
        .sheet(item: $draft) { draft in BookEditor(draft: draft) { dismiss() }.closesForSession() }
        .sheet(item: $editing) { BookPage(book: $0).closesForSession() }
        .sheet(isPresented: $showScanner) {
            NavigationStack {
                BarcodeScanner { code in showScanner = false; text = code }
                    .ignoresSafeArea()
                    .navigationTitle("Scan the barcode")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { showScanner = false } }
                    }
            }
            .closesForSession()
        }
        .alert("The camera is off for Reading Log", isPresented: $cameraDenied) {
            Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Allow the camera in Settings to scan barcodes.") }
    }

    @ViewBuilder private var rows: some View {
        Section {
            Picker("Language", selection: $language) {
                ForEach(SearchLanguage.allCases) { Text($0.title).tag($0) }
            }
        }
        if text.isEmpty {
            Section {
                if DataScannerViewController.isSupported {
                    Button("Scan a barcode", systemImage: "barcode.viewfinder") { Task { await scan() } }
                }
                Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft() }
            } footer: { Text("Book details come from Open Library, Google Books and Audible.") }
        }
        if !mine.isEmpty {
            Section("Your library") {
                ForEach(mine) { book in
                    Button { editing = book } label: { line(book.title, book.author) { CoverView(book: book, width: 40) } }
                }
            }
        }
        if !search.audiobooks.isEmpty {
            Section("Audiobooks") {
                ForEach(search.audiobooks.prefix(4)) { found in row(found) }
            }
        }
        if !search.results.isEmpty {
            Section {
                ForEach(search.results) { found in row(found) }
            } header: { Text("Books") } footer: {
                if !search.audiobooks.isEmpty { Text("Audiobooks come with their length filled in. Check it matches your copy.") }
            }
        }
        switch search.phase {
        case .loading: HStack { Spacer(); ProgressView(); Spacer() }
        case .failed:
            Label("Couldn't search right now. Check your connection, or type the book in.", systemImage: "wifi.exclamationmark")
                .foregroundStyle(quiet)
            Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft(title: text) }
        case .done where search.results.isEmpty && search.audiobooks.isEmpty:
            Text("No books found for “\(text)”").foregroundStyle(quiet)
            Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft(title: text) }
        default: EmptyView()
        }
    }

    private func row(_ found: FoundBook) -> some View {
        Button { draft = BookDraft(found) } label: {
            HStack(spacing: 14) {
                AsyncImage(url: found.coverURL) { $0.resizable().scaledToFill() } placeholder: {
                    Color(.systemGray5).overlay { Image(systemName: found.isAudio ? "headphones" : "book.closed").foregroundStyle(.secondary) }
                }
                .frame(width: found.isAudio ? 68 : 52, height: found.isAudio ? 68 : 78)
                .clipShape(.rect(cornerRadius: 10))
                .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                .frame(width: 68)
                VStack(alignment: .leading, spacing: 3) {
                    Text(found.title).font(.headline).lineLimit(2)
                    Text(found.author).font(.subheadline).foregroundStyle(quiet).lineLimit(1)
                    Label(details(found), systemImage: found.isAudio ? "headphones" : "book")
                        .font(.caption.weight(.medium)).foregroundStyle(quiet).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(quiet).accessibilityHidden(true)
            }
            .padding(.vertical, 4)
        }
    }

    private func details(_ found: FoundBook) -> String {
        let length = found.isAudio ? (found.audioMinutes * 60).hoursMinutes : found.pages > 0 ? found.pages.of("page") : nil
        return [length, found.source].compactMap { $0 }.joined(separator: " · ")
    }

    private func line(_ title: String, _ author: String, @ViewBuilder cover: () -> some View) -> some View {
        HStack(spacing: 12) {
            cover()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).lineLimit(2)
                Text(author)
                    .font(.subheadline).foregroundStyle(quiet).lineLimit(1)
            }
        }
    }

    /// Asks for the camera first, as the scanner shows only black without it.
    private func scan() async {
        if await AVCaptureDevice.requestAccess(for: .video) { showScanner = true } else { cameraDenied = true }
    }
}

extension Companion.Theme {
    /// Rows of a list on top of the backdrop.
    var rowColor: Color { isLowerDark ? Color.black.opacity(0.25) : Color.white.opacity(0.5) }
}

struct BarcodeScanner: UIViewControllerRepresentable {
    var onFound: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFound) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13])], isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (String) -> Void
        private var done = false
        init(_ onFound: @escaping (String) -> Void) { self.onFound = onFound }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                guard !done, let value = code.payloadStringValue, OpenLibrary.isBookBarcode(value) else { continue }
                done = true
                dataScanner.stopScanning()
                onFound(value)
            }
        }
    }
}
