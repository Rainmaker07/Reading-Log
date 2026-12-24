import SwiftUI

struct CoverView: View {
    let title: String
    let author: String
    let color: CoverColor
    var data: Data?
    var width: CGFloat
    var isAudio = false

    init(book: Book, width: CGFloat) {
        title = book.title; author = book.author; color = book.color; data = book.coverData
        isAudio = book.isAudio
        self.width = width
    }

    init(title: String, author: String, color: CoverColor, data: Data?, width: CGFloat) {
        self.title = title; self.author = author; self.color = color; self.data = data; self.width = width
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let data, let image = CoverImages.image(data, width: width) {
                Image(uiImage: image).resizable().scaledToFill().frame(width: width, height: width * 1.5)
            } else {
                color.color
                VStack(alignment: .leading) {
                    Text(title).font(.system(size: width * 0.13, weight: .bold)).lineLimit(4).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    Text(author).font(.system(size: width * 0.095)).lineLimit(2)
                }
                .foregroundStyle(color.text)
                .padding(width * 0.1)
                .padding(.leading, width * 0.04)
            }
            LinearGradient(colors: [.black.opacity(0.22), .white.opacity(0.18), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width * 0.09)
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(.rect(cornerRadius: max(3, width * 0.045)))
        .overlay(alignment: .bottomTrailing) {
            if isAudio {
                Image(systemName: "headphones")
                    .font(.system(size: max(9, width * 0.14), weight: .bold)).foregroundStyle(.white)
                    .padding(width * 0.05)
                    .background(.black.opacity(0.6), in: .circle)
                    .padding(width * 0.04)
            }
        }
        .shadow(color: .black.opacity(0.2), radius: 5, y: 3)
        .accessibilityHidden(true)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 26))
    }
}

struct ProgressLine: View {
    var value: Double
    var color: Color = .ink
    var body: some View {
        Capsule().fill(color.opacity(0.18))
            .overlay(alignment: .leading) {
                GeometryReader { geo in Capsule().fill(color).frame(width: geo.size.width * min(1, max(0, value))) }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
    }
}

/// Book spines on a shelf, with dashed gaps for the ones still to read.
struct ShelfView: View {
    var colors: [CoverColor]
    var goal: Int
    var perRow = 12
    var rowHeight: CGFloat = 104

    private var slots: Int { max(goal, colors.count, 1) }
    private var rows: Int { (slots + perRow - 1) / perRow }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<rows, id: \.self) { row in
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<perRow, id: \.self) { column in
                            spine(row * perRow + column)
                        }
                    }
                    .padding(.horizontal, 20)
                    .frame(height: rowHeight, alignment: .bottom)
                    Rectangle().fill(Color.wood).frame(height: 9)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(colors.count) of \(goal) books on the shelf")
    }

    @ViewBuilder private func spine(_ i: Int) -> some View {
        let height = rowHeight * (0.74 + CGFloat((i * 7) % 5) * 0.06)
        if i < colors.count {
            RoundedRectangle(cornerRadius: 3).fill(colors[i].color)
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.55)).frame(height: 3).padding(.top, 14) }
                .overlay(alignment: .leading) { Rectangle().fill(.white.opacity(0.2)).frame(width: 3) }
                .frame(height: height).frame(maxWidth: .infinity)
        } else if i < slots {
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(Color.ink.opacity(0.42), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .frame(height: height).frame(maxWidth: .infinity)
        } else {
            Color.clear.frame(height: 1).frame(maxWidth: .infinity)
        }
    }
}
