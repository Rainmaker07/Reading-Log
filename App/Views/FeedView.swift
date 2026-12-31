import SwiftUI
import SwiftData

/// What has happened in the group, newest first, with reactions and replies.
struct FeedView: View {
    var me: Profile

    @Environment(\.modelContext) private var context
    @Query private var books: [Book]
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
        var all: [Post] = []
        for person in everyone {
            for event in person.events ?? [] {
                // A recommendation is between two people.
                let isForOthers: Bool = event.kind == .recommends && person.member != me.member && event.to != me.member
                if !isForOthers { all.append(Post(person: person, event: event)) }
            }
        }
        all.sort { (first: Post, second: Post) -> Bool in first.event.date > second.event.date }
        return Array(all.prefix(25))
    }

    private var isReplying: Binding<Bool> {
        Binding(get: { replying != nil }, set: { (shown: Bool) in if !shown { replying = nil } })
    }

    var body: some View {
        VStack(spacing: 12) {
            month
            ForEach(posts) { post(for: $0) }
        }
        .alert("Reply", isPresented: isReplying) {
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

    private struct Reply: Identifiable {
        var name: String
        var comment: Profile.Comment
        var id: String { comment.id }
    }

    private func replies(to key: String) -> [Reply] {
        var all: [Reply] = []
        for person in everyone {
            let name: String = person.member == me.member ? "You" : person.name
            for comment in person.comments ?? [] where comment.on == key { all.append(Reply(name: name, comment: comment)) }
        }
        return all.sorted { (first: Reply, second: Reply) -> Bool in first.comment.date < second.comment.date }
    }

    private func stars(_ rating: Double) -> String {
        let half: String = rating.truncatingRemainder(dividingBy: 1) >= 0.5 ? "½" : ""
        return String(repeating: "★", count: Int(rating)) + half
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
        let key: String = post.key
        let reactions: [String] = everyone.compactMap { (person: Profile) -> String? in person.reactions?[key] }
        let comments: [Reply] = replies(to: key)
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
                              color: CoverColor(rawValue: post.event.color) ?? .tomato, data: cover(post.event), width: 42, isAudio: isAudio(post.event) ?? false)
                        .formatBadge(isAudio(post.event))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(words(post)).font(.subheadline.bold())
                    if let rating = post.event.rating { Text(stars(rating)).foregroundStyle(CoverColor.amber.color) }
                    if post.event.kind == .recommends, !isMine {
                        Button("Add to Up next") { add(post.event) }.inkButton().controlSize(.small)
                    }
                }
            }
            ForEach(comments) { reply in
                Text("\(reply.name): \(reply.comment.text)").font(.subheadline)
            }
            buttons(post, reactions: reactions)
        }
        .panel()
    }

    private func isAudio(_ event: Profile.Event) -> Bool? {
        event.audio ?? books.first { $0.title.localizedCaseInsensitiveCompare(event.title) == .orderedSame }?.isAudio
    }

    /// The cover that came with the news, or your own copy's if you have the book.
    private func cover(_ event: Profile.Event) -> Data? {
        event.cover ?? books.first { $0.coverData != nil && $0.title.localizedCaseInsensitiveCompare(event.title) == .orderedSame }?.coverData
    }

    private func buttons(_ post: Post, reactions: [String]) -> some View {
        let mine: String? = me.reactions?[post.key]
        return HStack(spacing: 6) {
            ForEach(["❤️", "👏", "🔥"], id: \.self) { emoji in
                let count: Int = reactions.filter { $0 == emoji }.count
                let label: String = count > 0 ? "\(emoji) \(count)" : emoji
                let ground: Color = mine == emoji ? Color.sun : Pastel.soft
                Button(label) { together.react(emoji, to: post.event.id, of: post.person.member) }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(ground, in: .capsule)
            }
            Button("Reply", systemImage: "bubble") { replying = post }.labelStyle(.iconOnly)
                .padding(.horizontal, 12).padding(.vertical, 6).background(Pastel.soft, in: .capsule)
        }
        .buttonStyle(.plain).font(.subheadline.bold())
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
