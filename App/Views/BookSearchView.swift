import SwiftUI
import SwiftData
import AVFoundation
import VisionKit

struct BookSearchView: View {
    var isSheet = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Query(sort: \Book.title) private var books: [Book]
    @State private var text = ""
    @State private var results: [FoundBook] = []
    @State private var state = Phase.idle
    @State private var searched = ""
    @State private var draft: BookDraft?
    @State private var editing: Book?
    @State private var showScanner = false
    @State private var cameraDenied = false

    private enum Phase { case idle, loading, done, failed }

    private var mine: [Book] {
        text.isEmpty ? [] : books.filter { $0.title.localizedCaseInsensitiveContains(text) || $0.author.localizedCaseInsensitiveContains(text) }
    }

    var body: some View {
        List {
            if text.isEmpty {
                Section {
                    if DataScannerViewController.isSupported {
                        Button("Scan a barcode", systemImage: "barcode.viewfinder") { Task { await scan() } }
                    }
                    Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft() }
                } footer: { Text("Book details come from Open Library.") }
            }
            if !mine.isEmpty {
                Section("Your library") {
                    ForEach(mine) { book in
                        Button { editing = book } label: { line(book.title, book.author, nil) { CoverView(book: book, width: 40) } }
                    }
                }
            }
            if !results.isEmpty {
                Section("Add a book") {
                    ForEach(results) { found in
                        Button { draft = BookDraft(found) } label: {
                            line(found.title, found.author, found.year) {
                                AsyncImage(url: found.coverURL) { $0.resizable().scaledToFill() } placeholder: { Color(.systemGray5) }
                                    .frame(width: 40, height: 60).clipShape(.rect(cornerRadius: 3))
                            }
                        }
                    }
                }
            }
            switch state {
            case .loading: HStack { Spacer(); ProgressView(); Spacer() }
            case .failed:
                Label("Couldn't reach Open Library. Check your connection, or type the book in.", systemImage: "wifi.exclamationmark")
                    .foregroundStyle(.secondary)
                Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft(title: text) }
            case .done where results.isEmpty:
                Text("No books found for “\(text)”").foregroundStyle(.secondary)
                Button("Type it in", systemImage: "square.and.pencil") { draft = BookDraft(title: text) }
            default: EmptyView()
            }
        }
        .foregroundStyle(.primary)
        .navigationTitle(isSheet ? "Add a book" : "Search")
        .navigationBarTitleDisplayMode(isSheet ? .inline : .large)
        .searchable(text: $text, prompt: "Title, author or ISBN")
        .toolbar {
            if isSheet { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .task(id: text) { await search() }
        .sheet(item: $draft) { draft in BookEditor(draft: draft) { if isSheet { dismiss() } }.closesForSession() }
        .sheet(item: $editing) { BookEditor(book: $0).closesForSession() }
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

    private func line(_ title: String, _ author: String, _ year: Int?, @ViewBuilder cover: () -> some View) -> some View {
        HStack(spacing: 12) {
            cover()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).lineLimit(2)
                Text(year.map { "\(author), \($0.formatted(.number.grouping(.never)))" } ?? author)
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    /// Asks for the camera first, as the scanner shows only black without it.
    private func scan() async {
        if await AVCaptureDevice.requestAccess(for: .video) { showScanner = true } else { cameraDenied = true }
    }

    private func search() async {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard query.count >= 3 else { results = []; state = .idle; return }
        // Coming back to this tab runs the search again, so keep what is already here.
        guard query != searched || state != .done else { return }
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        state = .loading
        do {
            let found = try await OpenLibrary.search(OpenLibrary.isbn(query).map { "isbn:" + $0 } ?? query)
            guard !Task.isCancelled else { return }
            results = found
            searched = query
            state = .done
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            state = .failed
        }
    }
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
