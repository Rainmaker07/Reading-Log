import SwiftUI

/// The books being read, large enough to tell apart by their covers.
struct BookSwitcher: View {
    /// Solid, the sheet wears the colours of the Today screen. See-through, it is the system's glass.
    let theme: Companion.Theme
    let books: [Book]
    let currentID: UUID?
    let pick: (UUID) -> Void
    let add: () -> Void

    @AppStorage("seeThroughBookSheet") private var isSeeThrough = false

    var body: some View {
        Group {
            if isSeeThrough {
                list
            } else {
                list
                    .presentationBackground(theme.backdrop)
                    .foregroundStyle(theme.lowerText)
                    .preferredColorScheme(theme.isLowerDark ? .dark : .light)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var list: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(books) { row($0) }
                    Button(action: add) {
                        Label("Add a book", systemImage: "plus").font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.glass)
                    .padding(.top, 4)
                }
                .padding(20)
            }
            .background { if !isSeeThrough { theme.backdrop.ignoresSafeArea() } }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSeeThrough ? "Solid" : "See-through") { isSeeThrough.toggle() }
                        .accessibilityIdentifier("sheetLook")
                }
            }
            .navigationTitle("Reading now")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func row(_ book: Book) -> some View {
        let isCurrent = book.id == currentID
        return Button { pick(book.id) } label: {
            HStack(spacing: 16) {
                CoverView(book: book, width: 76)
                    .formatBadge(book.isAudio)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title).font(.headline).lineLimit(2)
                    if !book.author.isEmpty { Text(book.author).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                    Text(book.placeText).font(.subheadline.weight(.semibold))
                    ProgressLine(value: book.progress, color: .primary).padding(.top, 2)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(isSeeThrough ? Color.primary.opacity(0.05) : theme.rowColor, in: .rect(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.primary, lineWidth: isCurrent ? 2.5 : 0))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
