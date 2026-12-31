import SwiftUI

/// Cancel, which asks first when there is something to lose.
struct CancelButton: View {
    let hasChanges: Bool
    let close: () -> Void
    @State private var isAsking = false

    var body: some View {
        Button("Cancel", systemImage: "xmark") { if hasChanges { isAsking = true } else { close() } }
            .confirmationDialog("Discard your changes?", isPresented: $isAsking, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive, action: close)
                Button("Keep editing", role: .cancel) {}
            }
    }
}

/// A number typed at the end of a row.
struct NumberRow: View {
    let title: String
    var prompt = "0"
    @Binding var value: Int?

    var body: some View {
        // Not LabeledContent, which makes VoiceOver say the name twice.
        HStack {
            Text(title).accessibilityHidden(true)
            TextField(prompt, value: $value, format: .number.grouping(.never))
                .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                .accessibilityLabel(title)
        }
    }
}

/// The note under a log entry, which can be a quote from the book.
struct NoteFields: View {
    @Binding var note: String
    @Binding var isQuote: Bool
    @Binding var page: Int?
    var hasPages = true

    var body: some View {
        TextField(isQuote ? "Quote" : "Note or quote", text: $note, axis: .vertical).lineLimit(1...8)
        if !note.isEmpty || isQuote {
            Toggle("This is a quote", isOn: $isQuote)
            if isQuote, hasPages { NumberRow(title: "On page", prompt: "Optional", value: $page) }
        }
    }
}

/// Up to five stars. Tap a star for it and again for a half, or slide along them.
struct StarRating: View {
    @Binding var rating: Double
    private static let size: CGFloat = 36, spacing: CGFloat = 6

    var body: some View {
        Stars(rating: rating, size: Self.size, spacing: Self.spacing)
            .contentShape(.rect)
            .onTapGesture { place in
                let star = Double(min(5, max(1, Int(place.x / (Self.size + Self.spacing)) + 1)))
                // The same star again goes to a half, and once more takes the rating away.
                rating = rating == star ? star - 0.5 : rating == star - 0.5 ? 0 : star
            }
            // Only sideways, so that scrolling past doesn't change anything.
            .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { slide in
                guard abs(slide.translation.width) > abs(slide.translation.height) else { return }
                let star = slide.location.x / (Self.size + Self.spacing)
                let new = min(5, max(0, (Double(star) * 2).rounded(.up) / 2))
                if new != rating { rating = new }
            })
            .sensoryFeedback(.selection, trigger: rating)
            .accessibilityElement()
            .accessibilityLabel("Rating")
            .accessibilityValue(rating == 0 ? "Not rated" : "\(rating.formatted()) of 5 stars")
            .accessibilityAdjustableAction { direction in
                rating = min(5, max(0, rating + (direction == .increment ? 0.5 : -0.5)))
            }
            .accessibilityIdentifier("rating")
    }
}

struct Stars: View {
    var rating: Double
    var size: CGFloat
    var spacing: CGFloat = 2

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { star in
                let filled = rating - Double(star - 1)
                Image(systemName: filled >= 0.75 ? "star.fill" : filled >= 0.25 ? "star.leadinghalf.filled" : "star")
                    .resizable().scaledToFit()
                    .foregroundStyle(filled >= 0.25 ? Color(hex: 0xE88A12) : Color.secondary.opacity(0.5))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rating.formatted()) of 5 stars")
    }
}
