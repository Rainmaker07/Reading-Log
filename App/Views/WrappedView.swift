import SwiftUI

/// A month or a year as a few cards to swipe through, ending with one to share.
struct WrappedView: View {
    let recap: Recap
    let title: String
    let finishes: [Finish]
    /// The books read, the one read most first.
    let read: [ReadBook]

    struct ReadBook: Identifiable {
        let book: Book
        let time: Recap.BookTime
        var id: UUID { book.id }

        var amount: String {
            [time.pages > 0 ? time.pages.of("page") : nil, time.seconds >= 60 ? time.seconds.hoursMinutes : nil]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    private var topBook: Book? { read.first?.book }

    private enum Page: Hashable { case intro, amount, bestDay, topBook, read, books, habit, summary }

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @State private var page = Page.intro
    @State private var picture: Image?

    private var pages: [Page] {
        var all: [Page] = [.intro]
        if !recap.isEmpty { all.append(.amount) }
        if recap.daysRead > 1, recap.bestDay != nil { all.append(.bestDay) }
        if topBook != nil { all.append(.topBook) }
        if read.count > 1 { all.append(.read) }
        if !finishes.isEmpty { all.append(.books) }
        if recap.daysRead > 1 { all.append(.habit) }
        return all + [.summary]
    }

    var body: some View {
        let pages = pages
        TabView(selection: $page) {
            ForEach(pages, id: \.self) { page in
                card(page)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 28).padding(.top, 76).padding(.bottom, 24)
                    .contentShape(.rect)
                    .onTapGesture { next(after: page, in: pages) }
                    .tag(page)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .overlay(alignment: .top) { top(pages) }
        .foregroundStyle(color(page).text)
        .background(color(page).color, ignoresSafeAreaEdges: .all)
        .animation(.smooth, value: page)
        .environment(\.colorScheme, color(page).text == .white ? .dark : .light)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .task { picture = draw(summary.frame(width: 360, height: 640)) }
    }

    private func color(_ page: Page) -> CoverColor {
        switch page {
        case .intro: .plum
        case .amount: .amber
        case .bestDay: .blue
        case .topBook: .teal
        case .read: .green
        case .books: .pink
        case .habit: .ink
        case .summary: .tomato
        }
    }

    private func next(after page: Page, in pages: [Page]) {
        if let i = pages.firstIndex(of: page), i + 1 < pages.count { withAnimation { self.page = pages[i + 1] } }
    }

    private func top(_ pages: [Page]) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 5) {
                let current = pages.firstIndex(of: page) ?? 0
                ForEach(pages.indices, id: \.self) { i in Capsule().opacity(i <= current ? 1 : 0.3).frame(height: 4) }
            }
            .accessibilityElement()
            .accessibilityLabel("Card \((pages.firstIndex(of: page) ?? 0) + 1) of \(pages.count)")
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44) }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Close")
            }
        }
        .padding(.horizontal, 20).padding(.top, 8)
    }

    @ViewBuilder private func card(_ page: Page) -> some View {
        switch page {
        case .intro:
            VStack(spacing: 24) {
                figure.frame(maxHeight: 320)
                Text("\(title), wrapped").font(.system(size: 40, weight: .heavy, design: .rounded)).multilineTextAlignment(.center)
                Text(recap.isEmpty ? "The books you finished" : "You read on \(recap.daysRead) of \(recap.daysInTime.of("day")).").font(.title3.weight(.medium))
            }
        case .amount:
            if recap.pages > 0 {
                big("You turned", "\(recap.pages.formatted())", recap.pages == 1 ? "page" : "pages", time.map { "In \($0)." })
            } else {
                big("You spent", (recap.readingSeconds + recap.listeningSeconds).hoursMinutes, "with your books", nil)
            }
        case .bestDay:
            if let best = recap.bestDay {
                big("Your best day was", best.date.formatted(.dateTime.day().month(.wide)),
                    [best.pages > 0 ? best.pages.of("page") : nil, best.seconds >= 60 ? best.seconds.hoursMinutes : nil].compactMap { $0 }.joined(separator: " in "),
                    "A \(best.date.formatted(.dateTime.weekday(.wide))) well spent.", lines: 1)
            }
        case .topBook:
            if let topBook {
                VStack(spacing: 22) {
                    Text("The book you read the most").font(.title2.bold()).multilineTextAlignment(.center)
                    CoverView(book: topBook, width: 190)
                    VStack(spacing: 4) {
                        Text(topBook.title).font(.title.bold()).multilineTextAlignment(.center)
                        Text(topBook.author).font(.title3)
                    }
                    if topBook.rating > 0 { stars(topBook.rating) }
                }
            }
        case .read:
            VStack(spacing: 22) {
                Text("What you read").font(.system(size: 36, weight: .heavy, design: .rounded))
                readList(limit: 5, width: 52)
            }
        case .books:
            VStack(spacing: 22) {
                Text("You finished \(finishes.count.of("book"))").font(.system(size: 36, weight: .heavy, design: .rounded)).multilineTextAlignment(.center)
                let columns = finishes.count <= 4 ? 2 : finishes.count <= 9 ? 3 : 4
                let width: CGFloat = columns == 2 ? 120 : columns == 3 ? 92 : 70
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns), spacing: 14) {
                    ForEach(finishes.suffix(16)) { CoverView(book: $0.book, width: width) }
                }
                if finishes.count > 16 { Text("and \(finishes.count - 16) more").font(.title3.bold()) }
            }
        case .habit:
            VStack(spacing: 40) {
                big("Your longest streak", recap.longestStreak.of("day"), "in a row", nil)
                if let time = recap.favouriteTime {
                    big("You read most", time == .night ? "at night" : "in the \(time.rawValue)", "", nil)
                }
            }
        case .summary:
            VStack(spacing: 18) {
                summary.clipShape(.rect(cornerRadius: 30))
                if let picture {
                    ShareLink(item: picture, preview: SharePreview("\(title) in books", image: picture)) {
                        Label("Share", systemImage: "square.and.arrow.up").font(.headline).padding(.horizontal, 12).frame(height: 44)
                    }
                    .buttonStyle(.glass)
                }
            }
        }
    }

    private func draw(_ view: some View) -> Image? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    private var time: String? {
        let seconds = recap.readingSeconds + recap.listeningSeconds
        return seconds >= 60 ? seconds.hoursMinutes : nil
    }

    private func stars(_ rating: Double) -> some View {
        Stars(rating: rating, size: 24, spacing: 5).padding(12).background(.white, in: .capsule)
    }

    private func big(_ before: String, _ number: String, _ after: String, _ note: String?, lines: Int = 2) -> some View {
        VStack(spacing: 8) {
            Text(before).font(.title2.weight(.semibold))
            Text(number).font(.system(size: 72, weight: .heavy, design: .rounded)).lineLimit(lines).minimumScaleFactor(0.4)
            if !after.isEmpty { Text(after).font(.title2.weight(.semibold)) }
            if let note { Text(note).font(.title3).padding(.top, 14).opacity(0.85) }
        }
        .multilineTextAlignment(.center)
    }

    private var figure: some View {
        let companion = settings.value.companion
        let colors = Array(finishes.map(\.book.color).suffix(3)) + [CoverColor.amber, .teal, .tomato]
        return CompanionView(companion: companion, layers: (0..<3).map { i in
            FillLayer(id: "\(i)", color: colors[i], top: Double(i + 1) / 3)
        })
        .aspectRatio(companion.artBox.width / companion.artBox.height, contentMode: .fit)
        .clipShape(.rect(cornerRadius: companion.kind == .scene ? 30 : 0))
    }

    /// Also drawn on its own as the picture to share.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    // Month and year on a line each, shrunk if need be rather than broken mid-word.
                    Text(title.replacingOccurrences(of: " ", with: "\n"))
                        .font(.system(size: 34, weight: .heavy, design: .rounded)).lineLimit(2).minimumScaleFactor(0.5)
                    Text("in books").font(.system(size: 22, weight: .bold, design: .rounded))
                }
                Spacer()
                figure.frame(width: 110, height: 120)
            }
            HStack(alignment: .top) {
                number("\(finishes.count)", finishes.count == 1 ? "book" : "books")
                if recap.pages > 0 { number(recap.pages.formatted(), "pages") }
                if let time { number(time, recap.readingSeconds == 0 ? "listening" : recap.listeningSeconds == 0 ? "reading" : "with books") }
            }
            HStack(alignment: .top) {
                number("\(recap.daysRead)", recap.daysRead == 1 ? "day read" : "days read")
                number("\(recap.longestStreak)", "in a row")
                if recap.fullDays > 0 { number("\(recap.fullDays)", recap.fullDays == 1 ? "goal met" : "goals met") }
            }
            // As many of the books as there is room for.
            ViewThatFits(in: .vertical) {
                readList(limit: 4, width: 40)
                readList(limit: 3, width: 40)
                readList(limit: 2, width: 34)
                readList(limit: 1, width: 34)
            }
            Spacer(minLength: 0)
            Text("Reading Log").font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(Color.ink)
        .padding(24)
        .frame(maxWidth: 360, maxHeight: 640, alignment: .topLeading)
        .background(Color.sun)
        .environment(\.colorScheme, .light)
    }

    private func readList(limit: Int, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(read.prefix(limit)) { item in
                HStack(spacing: 12) {
                    // Square and tall covers take the same room.
                    CoverView(book: item.book, width: width).frame(height: width * 1.5)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.book.title).font(.headline).lineLimit(1)
                        Text(item.amount).font(.subheadline.weight(.semibold)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            if read.count > limit { Text("and \(read.count - limit) more").font(.subheadline.bold()) }
        }
    }

    private func number(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.system(size: 28, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.system(size: 15, weight: .medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
