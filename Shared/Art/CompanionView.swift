import SwiftUI

/// The liquid's surface: a gentle wave whose height animates.
struct WaveShape: Shape {
    var level: Double
    var phase: Double = 0
    var animatableData: Double { get { level } set { level = newValue } }

    func path(in rect: CGRect) -> Path {
        guard level > 0.001 else { return Path() }
        let amplitude = rect.height * 0.014
        let y = rect.maxY - rect.height * (0.03 + 0.985 * level)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for step in 0...40 {
            let t = Double(step) / 40
            path.addLine(to: CGPoint(x: rect.minX + rect.width * t,
                                     y: y + amplitude * sin(t * .pi * 4 + phase)))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct ArtShape: Shape {
    let art: Path
    let box: CGRect
    func path(in rect: CGRect) -> Path {
        art.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / box.width, y: rect.height / box.height)
            .translatedBy(x: -box.minX, y: -box.minY))
    }
}

struct CompanionView: View {
    enum Detail { case full, glasses, none }

    let companion: Companion
    var layers: [FillLayer]
    var detail: Detail = .full
    var book: CoverColor?
    var base: Color?
    var wavy = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var level: Double { layers.map(\.top).max() ?? 0 }

    var body: some View {
        content
            .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.35), value: layers)
            .accessibilityElement()
            .accessibilityLabel("\(companion.title), \(Int((level * 100).rounded())) percent full")
    }

    @ViewBuilder private var content: some View {
        switch companion.kind {
        case .creature:
            creature.aspectRatio(companion.artBox.width / companion.artBox.height, contentMode: .fit)
        case .stack:
            PaperStackView(layers: layers, simple: detail == .none, base: base)
                .aspectRatio(companion.artBox.width / companion.artBox.height, contentMode: .fit)
        case .scene:
            SceneView(companion: companion, level: level, simple: detail == .none, base: base)
        }
    }

    @ViewBuilder private var creature: some View {
        let shape = ArtShape(art: companion.silhouette, box: companion.artBox)
        ZStack {
            shape.fill(base ?? companion.base)
            Group {
                if wavy && !reduceMotion && !Demo.isOn {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { time in
                        liquid(phase: time.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: .pi * 2) * 2)
                    }
                } else {
                    liquid(phase: 0)
                }
            }
            .clipShape(shape)
            if detail != .none { face }
        }
    }

    private func liquid(phase: Double) -> some View {
        ZStack {
            ForEach(layers.reversed()) { layer in
                WaveShape(level: layer.top, phase: phase).fill(layer.color.color)
            }
        }
    }

    private var face: some View {
        Canvas { context, size in
            let box = companion.artBox
            context.scaleBy(x: size.width / box.width, y: size.height / box.height)
            context.translateBy(x: -box.minX, y: -box.minY)
            let line = StrokeStyle(lineWidth: detail == .full ? 5 : 8, lineCap: .round, lineJoin: .round)
            func stroke(_ d: String, _ width: CGFloat = 4) {
                context.stroke(SVGPath.parse(d), with: .color(.ink),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            if detail == .full, companion == .cat || companion == .fox {
                for ear in ["M88 52L90 28L110 44Z", "M212 52L210 28L190 44Z"] {
                    context.fill(SVGPath.parse(ear), with: .color(.ink.opacity(0.14)))
                }
            }
            for x in [115.0, 185.0] {
                let lens = SVGPath.ellipse(x, 98, 25, 25)
                context.fill(lens, with: .color(.white))
                context.stroke(lens, with: .color(.ink), style: line)
            }
            guard detail == .full else { return }
            stroke("M140 95Q150 87 160 95", 5)
            for x in [119.0, 181.0] {
                context.fill(SVGPath.ellipse(x, 106, 9, 9), with: .color(.ink))
                context.fill(SVGPath.ellipse(x + 3, 102, 3, 3), with: .color(.white))
            }
            switch companion {
            case .owl, .penguin:
                let beak = SVGPath.parse("M139 122L161 122L150 142Z")
                context.fill(beak, with: .color(Color(hex: 0xFFB01F)))
                stroke("M139 122L161 122L150 142Z", 3)
            case .frog:
                stroke("M112 136Q150 160 188 136", 5)
            default:
                context.fill(SVGPath.parse("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), with: .color(.ink))
                stroke("M137 141Q144 148 150 139Q156 148 163 141")
            }
            if let book {
                context.fill(SVGPath.parse("M150 226L84 206L78 212L78 274L150 294L222 274L222 212L216 206Z"), with: .color(.white))
                for (side, shade) in [("M150 234L76 214L76 278L150 298Z", 0.2), ("M150 234L224 214L224 278L150 298Z", 0.34)] {
                    context.fill(SVGPath.parse(side), with: .color(book.color))
                    context.fill(SVGPath.parse(side), with: .color(.black.opacity(shade)))
                }
                for x in [80.0, 220.0] {
                    let paw = SVGPath.ellipse(x, 252, 15, 19)
                    context.fill(paw, with: .color(base ?? companion.base))
                    context.stroke(paw, with: .color(.ink.opacity(0.18)), lineWidth: 2)
                }
            }
        }
    }
}

/// Pages piling up towards the goal line.
struct PaperStackView: View {
    var layers: [FillLayer]
    var simple = false
    var base: Color?
    private static let sheets = 40

    private func color(_ index: Int) -> Color? {
        let position = (Double(index) + 0.5) / Double(Self.sheets)
        return layers.first { $0.top >= position }?.color.color
    }

    var body: some View {
        GeometryReader { geo in
            let unit = geo.size.height / 330
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                ForEach(0..<Self.sheets, id: \.self) { i in
                    if let fill = color(i) ?? (simple ? (base ?? Color.gray.opacity(0.2)) : nil) {
                        UnevenRoundedRectangle(topLeadingRadius: 2 * unit, topTrailingRadius: 2 * unit)
                            .fill(simple ? fill : Color.white)
                            .overlay(alignment: .leading) {
                                if !simple { Rectangle().fill(fill).frame(width: width * 0.12) }
                            }
                            .overlay(alignment: .bottom) {
                                if !simple { Rectangle().fill(.black.opacity(0.16)).frame(height: 1.5 * unit) }
                            }
                            .frame(width: width * 0.72 + CGFloat((i * 37) % 13) * unit, height: 7 * unit)
                            .offset(x: width * 0.12 + CGFloat((i * 23) % 12) * unit,
                                    y: geo.size.height - CGFloat(i + 1) * 7 * unit - 28 * unit)
                            .transition(.offset(y: -60).combined(with: .opacity))
                    }
                }
                RoundedRectangle(cornerRadius: 5 * unit)
                    .fill(simple ? Color.gray.opacity(0.5) : .ink)
                    .frame(width: width * 0.84, height: 28 * unit)
                    .offset(x: width * 0.08, y: geo.size.height - 28 * unit)
                if !simple {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 20 * unit))
                        p.addLine(to: CGPoint(x: width, y: 20 * unit))
                    }
                    .stroke(Color.ink.opacity(0.6), style: StrokeStyle(lineWidth: 3 * unit, dash: [10 * unit, 7 * unit]))
                }
            }
        }
    }
}

/// A landscape painted from the ground up.
struct SceneView: View {
    let companion: Companion
    var level: Double
    var simple = false
    var base: Color?

    private struct Piece { var d: String; var color: UInt32; var outline = true }

    var body: some View {
        ZStack {
            if simple { base ?? Color.gray.opacity(0.2) } else {
                Color.white
                Canvas { context, size in draw(&context, size, painted: false) }
            }
            Canvas { context, size in draw(&context, size, painted: true) }
                .mask(WaveShape(level: level))
        }
        .clipped()
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize, painted: Bool) {
        let box = companion.artBox
        let scale = max(size.width / box.width, size.height / box.height)
        context.translateBy(x: (size.width - box.width * scale) / 2, y: size.height - box.height * scale)
        context.scaleBy(x: scale, y: scale)
        for piece in pieces {
            let path = SVGPath.parse(piece.d)
            if painted {
                context.fill(path, with: .color(Color(hex: piece.color)))
            } else if piece.outline {
                context.fill(path, with: .color(.white))
                context.stroke(path, with: .color(Color(hex: 0xA9A39A)),
                               style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 7]))
            }
        }
    }

    private static func circle(_ x: Int, _ y: Int, _ r: Int) -> String {
        let k = Int(Double(r) * 0.552)
        return "M\(x) \(y - r)C\(x + k) \(y - r) \(x + r) \(y - k) \(x + r) \(y)C\(x + r) \(y + k) \(x + k) \(y + r) \(x) \(y + r)C\(x - k) \(y + r) \(x - r) \(y + k) \(x - r) \(y)C\(x - r) \(y - k) \(x - k) \(y - r) \(x) \(y - r)Z"
    }
    private static func tree(_ x: Int, _ y: Int, _ h: Int) -> String {
        "M\(x) \(y - h)L\(x + h * 2 / 7) \(y - h * 2 / 5)H\(x + h / 6)L\(x + h * 2 / 5) \(y)H\(x - h * 2 / 5)L\(x - h / 6) \(y - h * 2 / 5)H\(x - h * 2 / 7)Z"
    }

    private var pieces: [Piece] {
        switch companion {
        case .sea:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xBFE6F2, outline: false),
             Piece(d: Self.circle(290, 150, 42), color: 0xFFC94A),
             Piece(d: "M-20 262H410V520H-20Z", color: 0x2B86B8),
             Piece(d: "M150 250L222 120L222 250Z", color: 0xFFFFFF),
             Piece(d: "M232 250L232 142L286 250Z", color: 0xF2553D),
             Piece(d: "M136 262H302C296 288 280 300 262 300H172C154 300 142 284 136 262Z", color: 0x8F2413),
             Piece(d: "M-20 330C50 310 110 346 190 328S330 312 410 334V520H-20Z", color: 0x159A94),
             Piece(d: "M-20 396C60 372 140 408 220 390S350 378 410 398V520H-20Z", color: 0xF7D79A),
             Piece(d: "M66 470L104 396L142 470Z", color: 0xF2553D),
             Piece(d: "M-20 462C100 444 260 476 410 454V520H-20Z", color: 0x7A5A2B)]
        case .city:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xFFD3B0, outline: false),
             Piece(d: Self.circle(110, 150, 40), color: 0xF2553D),
             Piece(d: "M-20 260H40V220H96V280H150V200H206V250H262V180H318V240H410V520H-20Z", color: 0xF7A08C),
             Piece(d: "M-20 350H20V290H86V330H120V240L146 210L172 240V320H226V270H292V310H330V260H410V520H-20Z", color: 0xC24F76),
             Piece(d: "M-20 420H60V360H110V400H176V340H240V390H300V350H352V410H410V520H-20Z", color: 0x5B4A9C),
             Piece(d: "M74 374H86V388H74ZM192 356H204V370H192ZM214 380H226V394H214ZM314 366H326V380H314Z", color: 0xFFC94A, outline: false),
             Piece(d: "M-20 462C100 446 260 470 410 452V520H-20Z", color: 0x2C2F5B)]
        default:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xD8EEF8, outline: false),
             Piece(d: Self.circle(286, 132, 40), color: 0xFFC94A),
             Piece(d: "M-20 280L70 176L128 240L206 140L300 250L346 206L410 280V520H-20Z", color: 0x8FB8D8),
             Piece(d: "M-20 330C60 268 130 288 190 310S320 268 410 304V520H-20Z", color: 0xF7A08C),
             Piece(d: "M-20 392C70 340 150 380 230 360S340 332 410 370V520H-20Z", color: 0xF2553D),
             Piece(d: Self.tree(70, 376, 60), color: 0x7D1F10),
             Piece(d: Self.tree(112, 380, 44), color: 0x7D1F10),
             Piece(d: "M-20 456C90 406 200 456 280 432S370 416 410 426V520H-20Z", color: 0x159A94),
             Piece(d: Self.tree(312, 444, 80), color: 0x0B4B4A),
             Piece(d: Self.tree(356, 440, 58), color: 0x0B4B4A),
             Piece(d: "M146 470L166 432H222L242 470Z", color: 0xFFC94A),
             Piece(d: "M-20 470C100 450 250 480 410 458V520H-20Z", color: 0x0B4B4A)]
        }
    }
}
