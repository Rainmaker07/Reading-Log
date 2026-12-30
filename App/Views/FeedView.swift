import SwiftUI
import SwiftData

/// What has happened in the group, newest first, with reactions and replies.
struct FeedView: View {
    var me: Profile

    @Environment(\.modelContext) private var context
    @State private var together = TogetherStore.shared
    @State private var replying: Post?
    @State private var reply = ""

    private struct Post: Identifiable {
        var person: Profile
        var event: Profile.Event
        var key: String { TogetherStore.key(person.member, event.id) }
        var id: String { key }
    }

    private var everyone: [Profile] { [me] + together.friends }

    private var posts: [Post] {
        everyone.flatMap { person in (person.events ?? []).map { Post(person: person, event: $0) } }
            // A recommendation is between two people.
            .filter { $0.event.kind != .recommends || $0.person.member == me.member || $0.event.to == me.member }
            .sorted { $0.event.date > $1.event.date }.prefix(25).map { $0 }
    }

    var body: some View {
        VStack(spacing: 12) {
            month
            ForEach(posts) { post(for: $0) }
        }
        .alert("Reply", isPresented: Binding(get: { replying != nil }, set: { if !$0 { replying = nil } })) {
            TextField("Say something", text: $reply)
            Button("Send") {
                if let replying { together.comment(reply, on: replying.key, of: replying.person.member) }
                reply = ""
            }
            Button("Cancel", role: .cancel) { reply = "" }
        }
    }

    @ViewBuilder private var month: some View {
        let finished = everyone.flatMap { $0.events ?? [] }
            .filter { $0.kind == .finished && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }.count
        let pages = everyone.reduce(0) { $0 + ($1.monthPages ?? 0) }
        VStack(alignment: .leading, spacing: 6) {
            Text("\(Date().formatted(.dateTime.month(.wide))) together").font(.footnote.bold()).foregroundStyle(CoverColor.plum.color)
            HStack(spacing: 28) {
                number(finished, finished == 1 ? "book" : "books")
                number(pages, "pages")
            }
        }
        .panel()
    }

    private func number(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text("\(value)").font(.title.weight(.heavy))
            Text(label).font(.caption.weight(.semibold))
        }
    }

    private func words(_ post: Post) -> String {
        switch post.event.kind {
        case .finished: "Finished \(post.event.title) 🎉"
        case .started: "Started \(post.event.title)"
        case .streak: "\((post.event.days ?? 0).of("day")) in a row 🔥"
        case .recommends:
            post.person.member == me.member ? "You recommended \(post.event.title)" : "Recommends \(post.event.title) for you"
        }
    }

    private func post(for post: Post) -> some View {
        let reactions = everyone.compactMap { $0.reactions?[post.key] }
        let comments = everyone.flatMap { person in (person.comments ?? []).filter { $0.on == post.key }.map { (person, $0) } }
            .sorted { $0.1.date < $1.1.date }
        let isMine = post.person.member == me.member
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Avatar(profile: post.person)
                VStack(alignment: .leading) {
                    Text(isMine ? "You" : post.person.name).font(.subheadline.bold())
                    Text(post.event.date, format: .relative(presentation: .named)).font(.caption)
                }
            }
            HStack(alignment: .top, spacing: 12) {
                if post.event.kind != .streak {
                    CoverView(title: post.event.title, author: post.event.author,
                              color: CoverColor(rawValue: post.event.color) ?? .tomato, data: nil, width: 42)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(words(post)).font(.subheadline.bold())
                    if let rating = post.event.rating { Text(String(repeating: "★", count: Int(rating)) + (rating.truncatingRemainder(dividingBy: 1) >= 0.5 ? "½" : "")).foregroundStyle(CoverColor.amber.color) }
                    if post.event.kind == .recommends, !isMine {
                        Button("Add to Up next") { add(post.event) }.buttonStyle(.glassProminent).controlSize(.small)
                    }
                }
            }
            ForEach(comments, id: \.1.id) { person, comment in
                Text("\(person.member == me.member ? "You" : person.name): \(comment.text)").font(.subheadline)
            }
            HStack(spacing: 6) {
                ForEach(["❤️", "👏", "🔥"], id: \.self) { emoji in
                    let count = reactions.filter { $0 == emoji }.count
                    Button(count > 0 ? "\(emoji) \(count)" : emoji) { together.react(emoji, to: post.event.id, of: post.person.member) }
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(me.reactions?[post.key] == emoji ? Color.sun : Pastel.soft, in: .capsule)
                }
                Button("Reply", systemImage: "bubble") { replying = post }.labelStyle(.iconOnly)
                    .padding(.horizontal, 12).padding(.vertical, 6).background(Pastel.soft, in: .capsule)
            }
            .buttonStyle(.plain).font(.subheadline.bold())
        }
        .panel()
    }

    private func add(_ event: Profile.Event) {
        var wanted = BookImport.Shelf()
        for book in (try? context.fetch(FetchDescriptor<Book>())) ?? [] { wanted.add(book.title, book.author, isbn: nil) }
        guard wanted.add(event.title, event.author, isbn: nil) else { return }
        let book = Book(title: event.title, author: event.author, totalPages: 0,
                        color: CoverColor(rawValue: event.color) ?? .tomato, status: .wantToRead)
        book.needsDetails = true
        context.insert(book)
        if ReadingActions.save(context) { BookDetails.fill(in: context) }
    }
}
