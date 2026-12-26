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
    @State private var covers: [Int] = []
    @State private var phase = BookSearch.Phase.loading
    @State private var loading: Int?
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
                Section("Other editions") {
                    if !covers.isEmpty { grid }
                    switch phase {
                    case .loading: HStack { Spacer(); ProgressView(); Spacer() }
                    case .failed: Text("Couldn't reach Open Library. Check your connection.").foregroundStyle(.secondary)
                    default: if covers.isEmpty { Text("No other covers found").foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Cover")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .task {
            do {
                covers = Demo.isOn ? [] : try await OpenLibrary.covers(title: title, author: author)
                phase = .done
            } catch { phase = .failed }
        }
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

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
            ForEach(covers, id: \.self) { id in
                Button { Task { await use(edition: id) } } label: {
                    AsyncImage(url: OpenLibrary.coverURL(id, "M")) { $0.resizable().scaledToFill() } placeholder: { Color(.systemGray5) }
                        .frame(width: 92, height: 138)
                        .clipShape(.rect(cornerRadius: 5))
                        .overlay { if loading == id { ProgressView().controlSize(.large) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cover \((covers.firstIndex(of: id) ?? 0) + 1)")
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

    private func use(edition id: Int) async {
        loading = id
        let data = await OpenLibrary.cover(id: id)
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
