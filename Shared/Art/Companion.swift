import SwiftUI

/// The picture that fills as you read.
enum Companion: String, CaseIterable, Codable, Identifiable {
    case cat, bear, owl, rabbit, mouse, penguin, fox, frog
    case dog, capybara, panda, koala, elephant, giraffe, lion, hedgehog
    case raccoon, sloth, pig, sheep, duck, axolotl, dragon
    /// Earned only by reading with someone.
    case meerkat, redPanda, lemur, toucan, chameleon, okapi, quokka, fennec, pangolin, narwhal
    /// Earned by how you read. See Feats.
    case bat, rooster, whale, tortoise, kangaroo, raven, unicorn, octopus, squirrel, polarBear
    case stack
    case openBook, bookshelf, inkwell, typewriter, tea
    case hills, sea, city
    case desert, reef, winter, space, balloons

    enum Kind { case creature, stack, object, scene }
    enum Unlock: Equatable { case free, fullDays(Int), streak(Int), books(Int), together(String), feat(String, goal: Int, noun: String) }

    struct Theme {
        var ground: Color
        var lower: Color
        var lowerText: Color = .ink
        var isLowerDark: Bool { lowerText == .white }
        /// Fills a whole sheet. Scenes have no ground of their own, so they lend the colour below.
        var backdrop: Color { isLowerDark ? lower : ground }
    }

    var id: String { rawValue }

    var kind: Kind {
        switch self {
        case .stack: .stack
        case .openBook, .bookshelf, .inkwell, .typewriter, .tea: .object
        case .hills, .sea, .city, .desert, .reef, .winter, .space, .balloons: .scene
        default: .creature
        }
    }

    var title: String {
        switch self {
        case .stack: "Paper stack"
        case .hills: "Hills"
        case .redPanda: "Red panda"
        case .lemur: "Ring-tailed lemur"
        case .fennec: "Fennec fox"
        case .polarBear: "Polar bear"
        case .sea: "Seaside"
        case .reef: "Coral reef"
        case .openBook: "Open book"
        case .inkwell: "Ink and quill"
        case .tea: "Tea and books"
        default: rawValue.capitalized
        }
    }

    var fullMessage: String {
        switch kind {
        case .creature: "\(title) is full!"
        case .stack: "The stack is complete!"
        case .object, .scene: "The picture is finished!"
        }
    }

    var unlock: Unlock {
        switch self {
        case .cat, .bear, .owl, .stack, .hills: .free
        case .dog, .capybara, .desert, .openBook, .tea: .free
        case .hedgehog: .fullDays(2)
        case .panda: .streak(3)
        case .pig: .books(1)
        case .sheep: .streak(4)
        case .elephant: .books(2)
        case .reef: .fullDays(5)
        case .koala: .fullDays(6)
        case .winter: .streak(6)
        case .balloons: .books(4)
        case .duck: .fullDays(8)
        case .bookshelf: .books(6)
        case .raccoon: .streak(10)
        case .inkwell: .fullDays(12)
        case .axolotl: .books(8)
        case .lion: .streak(14)
        case .giraffe: .fullDays(15)
        case .sloth: .fullDays(20)
        case .typewriter: .streak(21)
        case .dragon: .books(15)
        case .space: .fullDays(30)
        case .rabbit: .fullDays(4)
        case .sea: .streak(5)
        case .mouse: .streak(7)
        case .penguin: .books(3)
        case .city: .books(5)
        case .frog: .fullDays(10)
        case .fox: .books(10)
        case .meerkat: .together("Be in a group with someone")
        case .redPanda: .together("Start a buddy read")
        case .lemur: .together("Read on the same day as them, 5 times")
        case .toucan: .together("Write 10 buddy-read notes")
        case .chameleon: .together("Finish a book they finished")
        case .okapi: .together("Hit the group goal 4 weeks")
        case .quokka: .together("Send 10 reactions")
        case .fennec: .together("Both read 7 days in a row")
        case .pangolin: .together("Hit the group goal once")
        case .narwhal: .together("Finish 3 buddy reads")
        case .bat: .feat("Read after 10 pm on 5 nights", goal: 5, noun: "night")
        case .rooster: .feat("Read before 8 am on 5 mornings", goal: 5, noun: "morning")
        case .whale: .feat("Listen to audiobooks for 25 hours", goal: 25, noun: "hour")
        case .tortoise: .feat("Finish a book 2 months after starting it", goal: 1, noun: "book")
        case .kangaroo: .feat("Finish a book you'd given up on", goal: 1, noun: "book")
        case .raven: .feat("Finish 3 mysteries", goal: 3, noun: "book")
        case .unicorn: .feat("Finish 3 fantasy books", goal: 3, noun: "book")
        case .octopus: .feat("Finish 3 sci-fi books", goal: 3, noun: "book")
        case .squirrel: .feat("Save 20 quotes", goal: 20, noun: "quote")
        case .polarBear: .feat("Read 10 days in one December", goal: 10, noun: "day")
        }
    }

    var isForTogether: Bool {
        if case .together = unlock { true } else { false }
    }

    var isFeat: Bool {
        if case .feat = unlock { true } else { false }
    }

    /// The animal's own colour, to show it off in the gallery.
    var coat: UInt32? {
        switch self {
        case .meerkat: 0xD99A4E
        case .redPanda: 0xD4572E
        case .lemur: 0x8A93A3
        case .toucan: 0x2B2D42
        case .chameleon: 0x3BA55C
        case .okapi: 0x6B3426
        case .quokka: 0xA9743F
        case .fennec: 0xE0B25E
        case .pangolin: 0xB0703A
        case .narwhal: 0x4A90B8
        case .bat: 0x6A4F8F
        case .rooster: 0xD9812F
        case .whale: 0x2F63A8
        case .tortoise: 0x8CB04C
        case .kangaroo: 0xC58A52
        case .raven: 0x2B2F45
        case .unicorn: 0xB99BE6
        case .octopus: 0xD4569B
        case .squirrel: 0xBD622C
        case .polarBear: 0xCFE0F0
        default: nil
        }
    }

    var unlockHint: String {
        switch unlock {
        case .free: "Ready"
        case .fullDays(let n): "Meet your goal on \(n) days"
        case .streak(let n): "Read \(n) days in a row"
        case .books(let n): "Finish " + n.of("book")
        case .together(let hint): hint
        case .feat(let hint, _, _): hint
        }
    }

    /// How far along a locked picture is, such as 4 of 7 days.
    func progress(fullDays: Int, longestStreak: Int, books: Int, feats: [Companion: Int] = [:]) -> (done: Int, goal: Int, text: String)? {
        let (done, goal, noun): (Int, Int, String)
        switch unlock {
        case .free, .together: return nil
        case .feat(_, let n, let what): (done, goal, noun) = (feats[self] ?? 0, n, what)
        case .fullDays(let n): (done, goal, noun) = (fullDays, n, "day")
        case .streak(let n): (done, goal, noun) = (longestStreak, n, "day")
        case .books(let n): (done, goal, noun) = (books, n, "book")
        }
        return (min(done, goal), goal, "\(min(done, goal)) of \(goal.of(noun))")
    }

    func isUnlocked(fullDays: Int, longestStreak: Int, books: Int) -> Bool {
        switch unlock {
        case .free: true
        case .fullDays(let n): fullDays >= n
        case .streak(let n): longestStreak >= n
        case .books(let n): books >= n
        // Given out by Together, then kept in the settings.
        case .together: false
        // Counted from the log by Feats.
        case .feat: false
        }
    }

    var theme: Theme {
        switch self {
        case .cat: Theme(ground: .sun, lower: Color(hex: 0xFFB82E))
        case .bear: Theme(ground: Color(hex: 0x8FCBF5), lower: Color(hex: 0x6DB6EA))
        case .owl: Theme(ground: Color(hex: 0xC9B8F0), lower: Color(hex: 0xB5A0E6))
        case .rabbit: Theme(ground: Color(hex: 0xF9BFD0), lower: Color(hex: 0xF4A6BD))
        case .mouse: Theme(ground: Color(hex: 0xFFD9A0), lower: Color(hex: 0xFBC578))
        case .penguin: Theme(ground: Color(hex: 0xBDE7EE), lower: Color(hex: 0xFFFFFF))
        case .fox: Theme(ground: Color(hex: 0xBFE3A0), lower: Color(hex: 0xA3D27F))
        case .frog: Theme(ground: Color(hex: 0xF9A897), lower: Color(hex: 0xF4907C))
        case .meerkat: Theme(ground: Color(hex: 0xFFD9A0), lower: Color(hex: 0xFBC578))
        case .redPanda: Theme(ground: Color(hex: 0xBFE3A0), lower: Color(hex: 0xA3D27F))
        case .lemur: Theme(ground: Color(hex: 0xD8C8F2), lower: Color(hex: 0xC3AFE8))
        case .toucan: Theme(ground: Color(hex: 0xBDE7EE), lower: Color(hex: 0x9BD6E0))
        case .chameleon: Theme(ground: Color(hex: 0xFFE08A), lower: Color(hex: 0xF9CE5E))
        case .okapi: Theme(ground: Color(hex: 0xC4E3C8), lower: Color(hex: 0xA8D3AE))
        case .quokka: Theme(ground: Color(hex: 0xB8DDF5), lower: Color(hex: 0x93CBEF))
        case .fennec: Theme(ground: Color(hex: 0xF6D3B0), lower: Color(hex: 0xEDBB8B))
        case .pangolin: Theme(ground: Color(hex: 0xBDE7D8), lower: Color(hex: 0x9DD6C2))
        case .narwhal: Theme(ground: Color(hex: 0xCFC3F0), lower: Color(hex: 0xB7A7E6))
        case .bat: Theme(ground: Color(hex: 0xC9B8F0), lower: Color(hex: 0xB5A0E6))
        case .rooster: Theme(ground: Color(hex: 0xFFE08A), lower: Color(hex: 0xF9CE5E))
        case .whale: Theme(ground: Color(hex: 0xBDE7EE), lower: Color(hex: 0x9BD6E0))
        case .tortoise: Theme(ground: Color(hex: 0xF6D3B0), lower: Color(hex: 0xEDBB8B))
        case .kangaroo: Theme(ground: Color(hex: 0xFFD9A0), lower: Color(hex: 0xFBC578))
        case .raven: Theme(ground: Color(hex: 0xD8C8F2), lower: Color(hex: 0xC3AFE8))
        case .unicorn: Theme(ground: Color(hex: 0xB8DDF5), lower: Color(hex: 0x93CBEF))
        case .octopus: Theme(ground: Color(hex: 0xBDE7D8), lower: Color(hex: 0x9DD6C2))
        case .squirrel: Theme(ground: Color(hex: 0xBFE3A0), lower: Color(hex: 0xA3D27F))
        case .polarBear: Theme(ground: Color(hex: 0x8FCBF5), lower: Color(hex: 0x6DB6EA))
        case .stack: Theme(ground: Color(hex: 0xFF7A5F), lower: Color(hex: 0x8F2413), lowerText: .white)
        case .hills: Theme(ground: .white, lower: Color(hex: 0x0B4B4A), lowerText: .white)
        case .sea: Theme(ground: .white, lower: Color(hex: 0x7A5A2B), lowerText: .white)
        case .city: Theme(ground: .white, lower: Color(hex: 0x2C2F5B), lowerText: .white)
        case .dog: Theme(ground: Color(hex: 0xBFE0F7), lower: Color(hex: 0xA3CFEF))
        case .capybara: Theme(ground: Color(hex: 0xBFE3A0), lower: Color(hex: 0xA3D27F))
        case .panda: Theme(ground: Color(hex: 0xF9BFD0), lower: Color(hex: 0xF4A6BD))
        case .koala: Theme(ground: Color(hex: 0xC4E3C8), lower: Color(hex: 0xA8D3AE))
        case .elephant: Theme(ground: Color(hex: 0xFFD9A0), lower: Color(hex: 0xFBC578))
        case .giraffe: Theme(ground: Color(hex: 0xBDE7EE), lower: Color(hex: 0x9BD6E0))
        case .lion: Theme(ground: Color(hex: 0xFFE08A), lower: Color(hex: 0xF9CE5E))
        case .hedgehog: Theme(ground: Color(hex: 0xD8C8F2), lower: Color(hex: 0xC3AFE8))
        case .raccoon: Theme(ground: Color(hex: 0x8FCBF5), lower: Color(hex: 0x6DB6EA))
        case .sloth: Theme(ground: Color(hex: 0xCFE8B0), lower: Color(hex: 0xB5D88D))
        case .pig: Theme(ground: Color(hex: 0xBDE7D8), lower: Color(hex: 0x9DD6C2))
        case .sheep: Theme(ground: Color(hex: 0xB8DDF5), lower: Color(hex: 0x8FC97A))
        case .duck: Theme(ground: Color(hex: 0xA9DDF0), lower: Color(hex: 0x7CC5E0))
        case .axolotl: Theme(ground: Color(hex: 0xC9E9F0), lower: Color(hex: 0xA5D8E3))
        case .dragon: Theme(ground: Color(hex: 0xF6D3B0), lower: Color(hex: 0xEDBB8B))
        case .openBook: Theme(ground: Color(hex: 0xFFD98A), lower: Color(hex: 0xF6C35C))
        case .bookshelf: Theme(ground: Color(hex: 0xF3DDC2), lower: Color(hex: 0xE3C49E))
        case .inkwell: Theme(ground: Color(hex: 0xCFC3F0), lower: Color(hex: 0xB7A7E6))
        case .typewriter: Theme(ground: Color(hex: 0xBFE3DA), lower: Color(hex: 0x9DD0C4))
        case .tea: Theme(ground: Color(hex: 0xF9C6BC), lower: Color(hex: 0xF3AB9D))
        case .desert: Theme(ground: .white, lower: Color(hex: 0x7A3A1C), lowerText: .white)
        case .reef: Theme(ground: .white, lower: Color(hex: 0x14506B), lowerText: .white)
        case .winter: Theme(ground: .white, lower: Color(hex: 0x2C4A7C), lowerText: .white)
        case .space: Theme(ground: .white, lower: Color(hex: 0x3B2A70), lowerText: .white)
        case .balloons: Theme(ground: .white, lower: Color(hex: 0x1F5230), lowerText: .white)
        }
    }

    /// Unfilled body colour.
    var base: Color {
        switch self {
        case .cat, .mouse: Color(hex: 0xFFF1CC)
        default: .white
        }
    }

    var artBox: CGRect {
        switch self {
        case .rabbit: CGRect(x: 0, y: -46, width: 300, height: 386)
        case .cat, .mouse: CGRect(x: 0, y: 0, width: 320, height: 340)
        case .fox: CGRect(x: 0, y: 0, width: 334, height: 348)
        case .meerkat: CGRect(x: 0, y: 0, width: 305, height: 340)
        case .redPanda: CGRect(x: 0, y: 0, width: 314, height: 340)
        case .lemur: CGRect(x: 0, y: 0, width: 316, height: 340)
        case .toucan: CGRect(x: 0, y: 0, width: 300, height: 359)
        case .chameleon: CGRect(x: 0, y: 0, width: 315, height: 340)
        case .okapi: CGRect(x: 0, y: -4, width: 300, height: 344)
        case .quokka: CGRect(x: 0, y: 0, width: 314, height: 340)
        case .fennec: CGRect(x: 0, y: -28, width: 315, height: 368)
        case .pangolin: CGRect(x: 0, y: 0, width: 323, height: 340)
        case .narwhal: CGRect(x: 0, y: -42, width: 323, height: 382)
        case .bat: CGRect(x: -10, y: -12, width: 320, height: 352)
        case .rooster: CGRect(x: 0, y: -18, width: 334, height: 376)
        case .whale: CGRect(x: 0, y: -38, width: 340, height: 380)
        case .tortoise: CGRect(x: 0, y: 0, width: 300, height: 346)
        case .kangaroo: CGRect(x: 0, y: -20, width: 348, height: 374)
        case .raven: CGRect(x: 0, y: 0, width: 300, height: 366)
        case .unicorn: CGRect(x: 0, y: -42, width: 342, height: 382)
        case .octopus: CGRect(x: 0, y: 0, width: 300, height: 376)
        case .squirrel: CGRect(x: 0, y: -12, width: 354, height: 352)
        case .polarBear: CGRect(x: 0, y: 0, width: 300, height: 340)
        case .stack: CGRect(x: 0, y: 0, width: 300, height: 330)
        case .hills, .sea, .city, .desert, .reef, .winter, .space, .balloons: CGRect(x: 0, y: 0, width: 390, height: 500)
        case .dog, .bookshelf, .typewriter, .tea: CGRect(x: 0, y: 0, width: 320, height: 340)
        case .capybara, .giraffe: CGRect(x: 0, y: -16, width: 300, height: 356)
        case .lion: CGRect(x: 0, y: -30, width: 320, height: 370)
        case .hedgehog: CGRect(x: -2, y: -8, width: 304, height: 348)
        case .raccoon: CGRect(x: 0, y: 0, width: 330, height: 340)
        case .sheep: CGRect(x: 0, y: -12, width: 300, height: 356)
        case .duck: CGRect(x: 0, y: -10, width: 300, height: 356)
        case .axolotl: CGRect(x: -14, y: 0, width: 334, height: 340)
        case .dragon: CGRect(x: -12, y: -12, width: 338, height: 356)
        case .openBook: CGRect(x: 0, y: 34, width: 320, height: 310)
        case .inkwell: CGRect(x: 20, y: 0, width: 294, height: 340)
        default: CGRect(x: 0, y: 0, width: 300, height: 340)
        }
    }

    static let body = SVGPath.parse("M150 130C215 130 244 220 244 285Q244 330 205 330L95 330Q56 330 56 285C56 220 85 130 150 130Z")
    static let head = SVGPath.ellipse(150, 98, 84, 68)

    private static let silhouettes = Memo<Companion, Path> { $0.makeSilhouette() }

    var silhouette: Path { Self.silhouettes[self] }

    func makeSilhouette() -> Path {
        guard kind == .creature || kind == .object else { return Path() }
        let parts = (kind == .creature ? [Self.body, Self.head] : []) + (Artwork.of(self)?.parts ?? features)
        return parts.dropFirst().reduce(parts[0]) { $0.union($1) }
    }

    private var features: [Path] {
        switch self {
        case .cat: ["M72 84L78 16Q80 5 90 12L138 44Z", "M228 84L222 16Q220 5 210 12L162 44Z",
                    "M222 330C302 336 314 250 280 214C269 203 250 212 257 227C274 262 262 292 222 294Z"].map(SVGPath.parse)
        case .bear: [SVGPath.ellipse(86, 44, 29, 29), SVGPath.ellipse(214, 44, 29, 29)]
        case .owl: ["M70 92C62 60 62 30 68 16C92 24 116 32 136 40Z", "M230 92C238 60 238 30 232 16C208 24 184 32 164 40Z",
                    "M80 180C40 210 34 260 48 296L84 290Z", "M220 180C260 210 266 260 252 296L216 290Z"].map(SVGPath.parse)
        case .rabbit: [SVGPath.ellipse(112, 20, 20, 62, degrees: -8), SVGPath.ellipse(188, 20, 20, 62, degrees: 8)]
        case .mouse: [SVGPath.ellipse(74, 48, 42, 42), SVGPath.ellipse(226, 48, 42, 42),
                      SVGPath.parse("M225 330C290 334 304 300 296 262C294 250 284 252 285 264C288 300 268 316 225 314Z")]
        case .penguin: ["M84 170C44 200 34 240 34 262Q42 274 64 262L92 236Z", "M216 170C256 200 266 240 266 262Q258 274 236 262L208 236Z"].map(SVGPath.parse)
        case .fox: ["M66 96L62 14Q64 2 76 10L140 42Z", "M234 96L238 14Q236 2 224 10L160 42Z",
                    "M216 330C310 344 330 262 290 196C280 214 248 236 236 290Z"].map(SVGPath.parse)
        case .frog: [SVGPath.ellipse(108, 52, 34, 34), SVGPath.ellipse(192, 52, 34, 34),
                     SVGPath.ellipse(66, 318, 36, 14), SVGPath.ellipse(234, 318, 36, 14)]
        default: []
        }
    }
}
