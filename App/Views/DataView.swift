import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Bringing books in, and keeping a copy of everything.
struct DataView: View {
    private enum Choosing { case books, backup }

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var choosing = Choosing.books
    @State private var isChoosing = false
    @State private var isSaving = false
    @State private var file: BackupFile?
    @State private var backup: Backup?
    @State private var found: Found?
    @State private var message: Message?

    private struct Message { var title: String; var text: String }
    private struct Found { var source: String; var new: [BookImport.Item]; var known: Int; var unfinished: Int }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("Choose an export file", systemImage: "square.and.arrow.down") { choosing = .books; isChoosing = true }
                    Button("Find missing covers", systemImage: "photo.badge.magnifyingglass") { findCovers() }
                } header: { Text("Goodreads or StoryGraph") } footer: {
                    Text("""
                    Goodreads: on its website, open My Books, then Import and export, and choose Export Library.
                    StoryGraph: open Manage Account and choose Export StoryGraph Library.
                    Save the file on your iPhone, then choose it here. Covers and missing page counts are looked up online afterwards.
                    """)
                }
                Section {
                    Button("Save a backup", systemImage: "square.and.arrow.up") { makeBackup() }
                    Button("Restore a backup", systemImage: "arrow.counterclockwise") { choosing = .backup; isChoosing = true }
                } header: { Text("Backup") } footer: {
                    Text("One file with your books, covers, log, quotes and goals. Keep it in iCloud Drive or anywhere you like.")
                }
            }
            .navigationTitle("Import and backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
            .fileImporter(isPresented: $isChoosing,
                          allowedContentTypes: choosing == .backup ? [.json] : [.commaSeparatedText, .plainText]) { open($0) }
            .fileExporter(isPresented: $isSaving, document: file, contentType: .json,
                          defaultFilename: "Reading Log \(Stats.dayKey(Date(), .current))") { result in
                file = nil
                switch result {
                case .success: message = Message(title: "Backup saved", text: "Restore it here whenever you need it.")
                case .failure(let error): message = Message(title: "The backup wasn't saved", text: error.localizedDescription)
                }
            }
        }
        .alert(message?.title ?? "", isPresented: isShown($message)) {} message: { Text(message?.text ?? "") }
        .alert("Replace your log?", isPresented: isShown($backup), presenting: backup) { backup in
            Button("Replace everything", role: .destructive) { restore(backup) }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("The backup from \(backup.madeAt.formatted(date: .long, time: .shortened)) has \(backup.books.count.of("book")) and "
                 + (backup.entries.count == 1 ? "1 entry" : "\(backup.entries.count) entries") + ". It takes the place of everything in the app now.")
        }
        .alert("Add \((found?.new.count ?? 0).of("book"))?", isPresented: isShown($found), presenting: found) { found in
            Button("Add") { add(found) }
            Button("Cancel", role: .cancel) {}
        } message: { Text(summary($0)) }
    }

    private func isShown<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    private func findCovers() {
        let count = BookDetails.findCovers(in: context)
        message = count == 0 ? Message(title: "Every book has a cover", text: "")
            : Message(title: "Looking for \(count.of("cover"))", text: "They appear over the next few minutes while the app is open.")
    }

    private func makeBackup() {
        do {
            file = BackupFile(data: try Backup(from: context, settings: settings.value).data())
            isSaving = true
        } catch { message = Message(title: "The backup couldn't be made", text: error.localizedDescription) }
    }

    private func open(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isOutside = url.startAccessingSecurityScopedResource()
            defer { if isOutside { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            if choosing == .backup { backup = try Backup(data); return }
            let books = try BookImport(String(decoding: data, as: UTF8.self))
            let new = books.new(in: context)
            let found = Found(source: books.source, new: new, known: books.items.count - new.count, unfinished: books.unfinished)
            if new.isEmpty { message = Message(title: "Nothing new to add", text: summary(found)) } else { self.found = found }
        } catch { message = Message(title: "That file can't be used", text: error.localizedDescription) }
    }

    private func summary(_ found: Found) -> String {
        func count(_ status: BookStatus) -> Int { found.new.filter { $0.status == status }.count }
        var lines: [String] = []
        if !found.new.isEmpty {
            lines.append("From \(found.source): \(count(.finished)) finished, \(count(.reading)) reading now and \(count(.wantToRead)) up next.")
        }
        if found.known > 0 { lines.append("\(found.known.of("book")) already in your library.") }
        if found.unfinished > 0 { lines.append("\(found.unfinished.of("book")) you didn't finish left out.") }
        return lines.isEmpty ? "The file has no books in it." : lines.joined(separator: "\n")
    }

    private func add(_ found: Found) {
        guard BookImport.add(found.new, to: context) else { return }
        message = Message(title: "\(found.new.count.of("book")) added", text: "Covers follow over the next few minutes while the app is open.")
        BookDetails.fill(in: context)
    }

    private func restore(_ backup: Backup) {
        do {
            try backup.restore(in: context, settings: settings)
            if let id = session.state?.bookID, !backup.books.contains(where: { $0.id == id }) { session.end() }
            message = Message(title: "Your log is back", text: "\(backup.books.count.of("book")) restored.")
            guard settings.value.reminder != nil, !Demo.isOn else { return }
            Task { if await !Reminders.allow() { settings.value.reminder = nil } }
        } catch Backup.Problem.notSaved {
            // The app has already said so.
        } catch { message = Message(title: "The backup wasn't restored", text: error.localizedDescription) }
    }
}

/// What the Files app saves.
struct BackupFile: FileDocument {
    static let readableContentTypes = [UTType.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
