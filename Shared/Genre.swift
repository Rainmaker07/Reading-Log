import Foundation

enum Genre: String, CaseIterable, Codable, Identifiable {
    case mystery, fantasy, scifi, romance, history, poetry, biography, science, classics
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mystery: "Mystery"
        case .fantasy: "Fantasy"
        case .scifi: "Sci-fi"
        case .romance: "Romance"
        case .history: "History"
        case .poetry: "Poetry"
        case .biography: "Biography"
        case .science: "Ideas"
        case .classics: "Classics"
        }
    }
    var picture: [IconLayer] {
        switch self {
        case .mystery: Icons.mystery
        case .fantasy: Icons.fantasy
        case .scifi: Icons.scifi
        case .romance: Icons.romance
        case .history: Icons.history
        case .poetry: Icons.poetry
        case .biography: Icons.biography
        case .science: Icons.science
        case .classics: Icons.classics
        }
    }

    /// Catalogues describe books in their own words. The most telling ones are looked for first.
    private static let words: [(Genre, [String])] = [
        (.mystery, ["mystery", "detective", "crime", "thriller", "suspense"]),
        (.scifi, ["science fiction", "sci-fi", "dystopia"]),
        (.fantasy, ["fantasy", "fairy tale", "magic"]),
        (.romance, ["romance", "love stories"]),
        (.poetry, ["poetry", "poems"]),
        (.biography, ["biography", "autobiography", "memoir"]),
        (.classics, ["classic"]),
        (.history, ["history", "historical"]),
        (.science, ["popular science", "philosophy", "psychology", "self-help", "business", "science & "]),
    ]

    static func guess(_ subjects: [String]) -> Genre? {
        let subjects = subjects.map { $0.lowercased() }
        var best: (genre: Genre, count: Int)?
        for (genre, known) in words {
            let count = subjects.filter { subject in known.contains { subject.contains($0) } }.count
            if count > (best?.count ?? 0) { best = (genre, count) }
        }
        return best?.genre
    }
}
