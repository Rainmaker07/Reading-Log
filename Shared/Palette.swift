import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
    static let ink = Color(hex: 0x1D1D1F)
    static let sun = Color(hex: 0xFFC94A)
    static let wood = Color(hex: 0xA8651C)
}

/// The colour a book adds to the day's picture.
enum CoverColor: Int, CaseIterable, Codable, Identifiable {
    case tomato, teal, blue, pink, green, amber, ink, plum
    var id: Int { rawValue }

    var hex: UInt32 {
        switch self {
        case .tomato: 0xF2553D
        case .teal: 0x159A94
        case .blue: 0x2F6FDE
        case .pink: 0xF58FB0
        case .green: 0x4F9D4A
        case .amber: 0xE88A12
        case .ink: 0x34343A
        case .plum: 0x84447E
        }
    }
    var color: Color { Color(hex: hex) }
    /// Text that stays readable on top of the colour.
    var text: Color {
        switch self {
        case .tomato, .teal, .pink, .green, .amber: .ink
        default: .white
        }
    }
    var name: String {
        switch self {
        case .tomato: "Tomato"
        case .teal: "Teal"
        case .blue: "Blue"
        case .pink: "Pink"
        case .green: "Green"
        case .amber: "Amber"
        case .ink: "Ink"
        case .plum: "Plum"
        }
    }

    static func nearest(red: Double, green: Double, blue: Double) -> CoverColor {
        func distance(_ c: CoverColor) -> Double {
            let r = Double((c.hex >> 16) & 0xff) / 255 - red
            let g = Double((c.hex >> 8) & 0xff) / 255 - green
            let b = Double(c.hex & 0xff) / 255 - blue
            return r * r + g * g + b * b
        }
        return allCases.min { distance($0) < distance($1) } ?? .tomato
    }
}
