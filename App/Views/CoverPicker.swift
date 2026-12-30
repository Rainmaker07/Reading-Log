import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Another cover: from the catalogue, your photos, the camera, or copied from any site.
struct CoverPicker: View {
    let title: String
    let author: String
    let hasCover: Bool
    let onPick: (Data?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var photo: PhotosPickerItem?
    @State private var showCamera = false
    @State private var cameraDenied = false
    @State private var covers: [URL] = []
    @State private var artwork: [URL] = []
    @State private var phase = BookSearch.Phase.loading
    @State private var loading: URL?
    @State private var problem = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PhotosPicker(selection: $photo, matching: .images) { Label("Choose a photo", systemImage: "photo") }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take a photo", systemImage: "camera") { Task { await openCamera() } }
                    }
                    LabeledContent("Paste a copied picture") {
                        PasteButton(supportedContentTypes: [.image]) { items in Task { await use(items) } }
                            .labelStyle(.iconOnly)
                    }
                    if hasCover { Button("Remove the cover", systemImage: "trash", role: .destructive) { onPick(nil); dismiss() } }
                } footer: {
                    Text("To use a cover from StoryGraph or another site, hold your finger on it there, choose Copy, then paste it here.")
                }
                if !artwork.isEmpty {
                    Section("Audiobook artwork") { grid(artwork, height: 92, name: "Audiobook cover") }
                }
                Section("Book editions") {
                    if !covers.isEmpty { grid(covers, height: 138, name: "Cover") }
                    switch phase {
                    case .loading: HStack { Spacer(); ProgressView(); Spacer() }
                    case .failed: Text("Couldn't search for covers. Check your connection.").foregroundStyle(.secondary)
                    default: if covers.isEmpty { Text("No other covers found").foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Cover")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .task { await find() }
        .onChange(of: photo) {
            guard let photo else { return }
            Task { use(try? await photo.loadTransferable(type: Data.self)) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in showCamera = false; if let image { use(image.jpegData(compressionQuality: 0.95)) } }
                .ignoresSafeArea()
                .closesForSession()
        }
        .alert("That picture can't be used", isPresented: $problem) {} message: { Text("Try another one.") }
        .alert("The camera is off for Reading Log", isPresented: $cameraDenied) {
            Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Allow the camera in Settings to take a photo of a cover.") }
    }

    /// Each catalogue adds what it has, and one that fails leaves the others.
    private func find() async {
        guard !Demo.isOn else { phase = .done; return }
        let words = "\(title) \(author)"
        async let heard = (try? await Audible.search(words)) ?? []
        async let sold = (try? await GoogleBooks.search(words)) ?? []
        var editions: [Int]?
        editions = try? await OpenLibrary.covers(title: title, author: author)
        let (audio, google) = await (heard, sold)
        var seen: Set<URL> = []
        artwork = audio.compactMap(\.imageURL).filter { seen.insert($0).inserted }.prefix(9).map { $0 }
        let printed = Array(google.compactMap(\.imageURL).prefix(9))
        let older: [URL] = (editions ?? []).compactMap { OpenLibrary.coverURL($0, "M") }
        covers = (printed + older).filter { seen.insert($0).inserted }
        phase = editions == nil && covers.isEmpty && artwork.isEmpty ? .failed : .done
    }

    private func grid(_ urls: [URL], height: CGFloat, name: String) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
            ForEach(urls, id: \.self) { url in
                Button { Task { await use(url) } } label: {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color(.systemGray5) }
                        .frame(width: 92, height: height)
                        .clipShape(.rect(cornerRadius: 11))
                        .overlay { if loading == url { ProgressView().controlSize(.large) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name) \((urls.firstIndex(of: url) ?? 0) + 1)")
            }
        }
        .padding(.vertical, 6)
        .disabled(loading != nil)
    }

    private func openCamera() async {
        if await AVCaptureDevice.requestAccess(for: .video) { showCamera = true } else { cameraDenied = true }
    }

    private func use(_ items: [NSItemProvider]) async {
        guard let item = items.first else { return }
        let data: Data? = await withCheckedContinuation { done in
            _ = item.loadDataRepresentation(for: .image) { data, _ in done.resume(returning: data) }
        }
        use(data)
    }

    private func use(_ url: URL) async {
        loading = url
        // Open Library keeps a larger one than the thumbnail.
        let large = URL(string: url.absoluteString.replacingOccurrences(of: "-M.jpg", with: "-L.jpg")) ?? url
        let data = await OpenLibrary.picture(at: large)
        loading = nil
        use(data)
    }

    private func use(_ data: Data?) {
        guard let data, let small = CoverImages.shrink(data) else { photo = nil; problem = true; return }
        onPick(small)
        dismiss()
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    let onDone: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onDone: (UIImage?) -> Void
        init(_ onDone: @escaping (UIImage?) -> Void) { self.onDone = onDone }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onDone(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onDone(nil) }
    }
}
