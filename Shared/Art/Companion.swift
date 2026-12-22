import SwiftUI

/// The picture that fills as you read.
enum Companion: String, CaseIterable, Codable, Identifiable {
    case cat, bear, owl, rabbit, mouse, penguin, fox, frog
    case stack
    case hills, sea, city

    enum Kind { case creature, stack, scene }
    enum Unlock: Equatable { case free, fullDays(Int), streak(Int), books(Int) }

    struct Theme {
        var ground: Color
        var lower: Color
        var lowerText: Color = .ink
        var isLowerDark: Bool { lowerText == .white }
    }

    var id: String { rawValue }

    var kind: Kind {
        switch self {
        case .stack: .stack
        case .hills, .sea, .city: .scene
        default: .creature
        }
    }

    var title: String {
        switch self {
        case .stack: "Paper stack"
        case .hills: "Hills"
        case .sea: "Seaside"
        case .city: "City"
        default: rawValue.capitalized
        }
    }

    var fullMessage: String {
        switch kind {
        case .creature: "\(title) is full!"
        case .stack: "The stack is complete!"
        case .scene: "The picture is finished!"
        }
    }

    var unlock: Unlock {
        switch self {
        case .cat, .bear, .owl, .stack, .hills: .free
        case .rabbit: .fullDays(4)
        case .sea: .streak(5)
        case .mouse: .streak(7)
        case .penguin: .books(3)
        case .city: .books(5)
        case .frog: .fullDays(10)
        case .fox: .books(10)
        }
    }

    var unlockHint: String {
        switch unlock {
        case .free: "Ready"
        case .fullDays(let n): "Meet your goal on \(n) days"
        case .streak(let n): "Read \(n) days in a row"
        case .books(let n): "Finish \(n) books"
        }
    }

    func isUnlocked(fullDays: Int, longestStreak: Int, books: Int) -> Bool {
        switch unlock {
        case .free: true
        case .fullDays(let n): fullDays >= n
        case .streak(let n): longestStreak >= n
        case .books(let n): books >= n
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
        case .stack: Theme(ground: Color(hex: 0xFF7A5F), lower: Color(hex: 0x8F2413), lowerText: .white)
        case .hills: Theme(ground: .white, lower: Color(hex: 0x0B4B4A), lowerText: .white)
        case .sea: Theme(ground: .white, lower: Color(hex: 0x7A5A2B), lowerText: .white)
        case .city: Theme(ground: .white, lower: Color(hex: 0x2C2F5B), lowerText: .white)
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
        case .stack: CGRect(x: 0, y: 0, width: 300, height: 330)
        case .hills, .sea, .city: CGRect(x: 0, y: 0, width: 390, height: 500)
        default: CGRect(x: 0, y: 0, width: 300, height: 340)
        }
    }

    private static let silhouettes: [Companion: Path] = {
        var all: [Companion: Path] = [:]
        for c in allCases where c.kind == .creature {
            let parts = [SVGPath.parse("M150 130C215 130 244 220 244 285Q244 330 205 330L95 330Q56 330 56 285C56 220 85 130 150 130Z"),
                         SVGPath.ellipse(150, 98, 84, 68)] + c.features
            all[c] = parts.dropFirst().reduce(parts[0]) { $0.union($1) }
        }
        return all
    }()

    var silhouette: Path { Self.silhouettes[self] ?? Path() }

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
