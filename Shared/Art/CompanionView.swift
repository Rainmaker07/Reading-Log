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

private enum Face {
    static let innerEars = SVGPath.parse("M88 52L90 28L110 44ZM212 52L210 28L190 44Z")
    static let bridge = SVGPath.parse("M140 95Q150 87 160 95")
    static let beak = SVGPath.parse("M139 122L161 122L150 142Z")
    static let grin = SVGPath.parse("M112 136Q150 160 188 136")
    static let nose = SVGPath.parse("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z")
    static let smile = SVGPath.parse("M137 141Q144 148 150 139Q156 148 163 141")
    static let pages = SVGPath.parse("M150 226L84 206L78 212L78 274L150 294L222 274L222 212L216 206Z")
    static let leftCover = SVGPath.parse("M150 234L76 214L76 278L150 298Z")
    static let rightCover = SVGPath.parse("M150 234L224 214L224 278L150 298Z")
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
    @State private var isOnScreen = true

    /// The surface holds still when nobody can see it or the battery is low.
    private var isStill: Bool { !isOnScreen || ProcessInfo.processInfo.isLowPowerModeEnabled }
    private var level: Double { layers.map(\.top).max() ?? 0 }

    var body: some View {
        content
            .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.35), value: layers)
            .accessibilityElement()
            .accessibilityLabel("\(companion.title), \(Int((level * 100).rounded())) percent full")
    }

    @ViewBuilder private var content: some View {
        switch companion.kind {
        case .creature, .object:
            figure.aspectRatio(companion.artBox.width / companion.artBox.height, contentMode: .fit)
        case .stack:
            PaperStackView(layers: layers, simple: detail == .none, base: base)
                .aspectRatio(companion.artBox.width / companion.artBox.height, contentMode: .fit)
        case .scene:
            SceneView(companion: companion, level: level, simple: detail == .none, base: base)
        }
    }

    @ViewBuilder private var figure: some View {
        let shape = ArtShape(art: companion.silhouette, box: companion.artBox)
        ZStack {
            shape.fill(base ?? companion.base)
            Group {
                if wavy && !reduceMotion && !Demo.isOn {
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { time in
                        liquid(phase: time.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: .pi * 2) * 2)
                    }
                    .onAppear { isOnScreen = true }
                    .onDisappear { isOnScreen = false }
                } else {
                    liquid(phase: 0)
                }
            }
            .clipShape(shape)
            if detail != .none {
                markings
                if companion.kind == .creature { face }
            }
        }
    }

    private func liquid(phase: Double) -> some View {
        ZStack {
            ForEach(layers.reversed()) { layer in
                WaveShape(level: layer.top, phase: phase).fill(layer.color.color)
            }
        }
    }

    /// Patches, stripes and lettering, kept inside the shape.
    @ViewBuilder private var markings: some View {
        if let art = Artwork.of(companion) {
            Canvas { context, size in
                let box = companion.artBox
                context.scaleBy(x: size.width / box.width, y: size.height / box.height)
                context.translateBy(x: -box.minX, y: -box.minY)
                context.clip(to: companion.silhouette)
                draw(art.under, in: context)
            }
        }
    }

    private func draw(_ marks: [Mark], in context: GraphicsContext) {
        for mark in marks {
            let color = GraphicsContext.Shading.color(Color(hex: mark.color).opacity(mark.opacity))
            if let width = mark.line {
                context.stroke(mark.path, with: color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            } else {
                context.fill(mark.path, with: color)
            }
        }
    }

    private var face: some View {
        Canvas { context, size in
            let box = companion.artBox
            context.scaleBy(x: size.width / box.width, y: size.height / box.height)
            context.translateBy(x: -box.minX, y: -box.minY)
            let line = StrokeStyle(lineWidth: detail == .full ? 5 : 8, lineCap: .round, lineJoin: .round)
            func stroke(_ path: Path, _ width: CGFloat = 4) {
                context.stroke(path, with: .color(.ink),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            if detail == .full, companion == .cat || companion == .fox {
                context.fill(Face.innerEars, with: .color(.ink.opacity(0.14)))
            }
            for x in [115.0, 185.0] {
                let lens = SVGPath.ellipse(x, 98, 25, 25)
                context.fill(lens, with: .color(.white))
                context.stroke(lens, with: .color(.ink), style: line)
            }
            guard detail == .full else { return }
            stroke(Face.bridge, 5)
            for x in [119.0, 181.0] {
                context.fill(SVGPath.ellipse(x, 106, 9, 9), with: .color(.ink))
                context.fill(SVGPath.ellipse(x + 3, 102, 3, 3), with: .color(.white))
            }
            if let art = Artwork.of(companion) {
                draw(art.over, in: context)
            } else {
                switch companion {
                case .owl, .penguin:
                    context.fill(Face.beak, with: .color(Color(hex: 0xFFB01F)))
                    stroke(Face.beak, 3)
                case .frog:
                    stroke(Face.grin, 5)
                default:
                    context.fill(Face.nose, with: .color(.ink))
                    stroke(Face.smile)
                }
            }
            if let book {
                context.fill(Face.pages, with: .color(.white))
                for (side, shade) in [(Face.leftCover, 0.2), (Face.rightCover, 0.34)] {
                    context.fill(side, with: .color(book.color))
                    context.fill(side, with: .color(.black.opacity(shade)))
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
        if simple { small } else { full }
    }

    /// One drawing rather than forty views, as a month shows 31 of these.
    private var small: some View {
        Canvas { context, size in
            let unit = size.height / 330
            for i in 0..<Self.sheets {
                context.fill(Path(sheetRect(i, size)), with: .color(color(i) ?? base ?? Color.gray.opacity(0.2)))
            }
            let board = CGRect(x: size.width * 0.08, y: size.height - 28 * unit, width: size.width * 0.84, height: 28 * unit)
            context.fill(Path(roundedRect: board, cornerRadius: 5 * unit), with: .color(.gray.opacity(0.5)))
        }
    }

    private func sheetRect(_ i: Int, _ size: CGSize) -> CGRect {
        let unit = size.height / 330
        return CGRect(x: size.width * 0.12 + CGFloat((i * 23) % 12) * unit,
                      y: size.height - CGFloat(i + 1) * 7 * unit - 28 * unit,
                      width: size.width * 0.72 + CGFloat((i * 37) % 13) * unit, height: 7 * unit)
    }

    private var full: some View {
        GeometryReader { geo in
            let unit = geo.size.height / 330
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                ForEach(0..<Self.sheets, id: \.self) { i in
                    if let fill = color(i) {
                        let rect = sheetRect(i, geo.size)
                        UnevenRoundedRectangle(topLeadingRadius: 2 * unit, topTrailingRadius: 2 * unit)
                            .fill(Color.white)
                            .overlay(alignment: .leading) { Rectangle().fill(fill).frame(width: width * 0.12) }
                            .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.16)).frame(height: 1.5 * unit) }
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                            .transition(.offset(y: -60).combined(with: .opacity))
                    }
                }
                RoundedRectangle(cornerRadius: 5 * unit)
                    .fill(Color.ink)
                    .frame(width: width * 0.84, height: 28 * unit)
                    .offset(x: width * 0.08, y: geo.size.height - 28 * unit)
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 20 * unit))
                    p.addLine(to: CGPoint(x: width, y: 20 * unit))
                }
                .stroke(Color.ink.opacity(0.6), style: StrokeStyle(lineWidth: 3 * unit, dash: [10 * unit, 7 * unit]))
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

    private struct Piece {
        let path: Path
        let color: UInt32
        let outline: Bool

        init(d: String, color: UInt32, outline: Bool = true) {
            path = SVGPath.parse(d)
            self.color = color
            self.outline = outline
        }
    }

    private static let known = Memo<Companion, [Piece]> { SceneView.pieces(of: $0) }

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
        for piece in Self.known[companion] {
            if painted {
                context.fill(piece.path, with: .color(Color(hex: piece.color)))
            } else if piece.outline {
                context.fill(piece.path, with: .color(.white))
                context.stroke(piece.path, with: .color(Color(hex: 0xA9A39A)),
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

    private static func pieces(of companion: Companion) -> [Piece] {
        switch companion {
        case .sea:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xBFE6F2, outline: false),
             Piece(d: circle(334, 192, 32), color: 0xFFC94A),
             Piece(d: "M-20 262H410V520H-20Z", color: 0x2B86B8),
             Piece(d: "M150 250L222 152L222 250Z", color: 0xFFFFFF),
             Piece(d: "M232 250L232 168L286 250Z", color: 0xF2553D),
             Piece(d: "M136 262H302C296 288 280 300 262 300H172C154 300 142 284 136 262Z", color: 0x8F2413),
             Piece(d: "M-20 330C50 310 110 346 190 328S330 312 410 334V520H-20Z", color: 0x159A94),
             Piece(d: "M-20 396C60 372 140 408 220 390S350 378 410 398V520H-20Z", color: 0xF7D79A),
             Piece(d: "M66 470L104 396L142 470Z", color: 0xF2553D),
             Piece(d: "M-20 462C100 444 260 476 410 454V520H-20Z", color: 0x7A5A2B)]
        case .city:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xFFD3B0, outline: false),
             Piece(d: circle(123, 226, 38), color: 0xF2553D),
             Piece(d: "M-20 260H40V220H96V280H150V200H206V250H262V180H318V240H410V520H-20Z", color: 0xF7A08C),
             Piece(d: "M-20 350H20V290H86V330H120V240L146 210L172 240V320H226V270H292V310H330V260H410V520H-20Z", color: 0xC24F76),
             Piece(d: "M-20 420H60V360H110V400H176V340H240V390H300V350H352V410H410V520H-20Z", color: 0x5B4A9C),
             Piece(d: "M74 374H86V388H74ZM192 356H204V370H192ZM214 380H226V394H214ZM314 366H326V380H314Z", color: 0xFFC94A, outline: false),
             Piece(d: "M-20 462C100 446 260 470 410 452V520H-20Z", color: 0x2C2F5B)]
        case .desert:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xFFE3BD, outline: false),
             Piece(d: "E288 206 36 36 0", color: 0xF2553D),
             Piece(d: "M-20 300H18L34 222H112L126 262H156L168 300H236L250 250H330L346 300H410V520H-20Z", color: 0xE58E6B),
             Piece(d: "M34 222H112L117 236H31ZM250 250H330L334 262H247Z", color: 0xC9694A, outline: false),
             Piece(d: "M-20 336C70 288 160 344 236 322S350 296 410 318V520H-20Z", color: 0xF7C66A),
             Piece(d: "M86 414V352H72Q52 352 52 332V306Q52 298 60 298Q68 298 68 306V330Q68 336 74 336H86V262Q86 246 100 246Q114 246 114 262V318H124Q130 318 130 312V288Q130 280 138 280Q146 280 146 288V314Q146 334 126 334H114V414Z", color: 0x3E8E5A),
             Piece(d: "M-20 396C90 416 170 350 270 368S370 384 410 366V520H-20Z", color: 0xE88A3A),
             Piece(d: "M296 442V398H286Q274 398 274 386V372Q274 366 280 366Q286 366 286 372V384Q286 388 290 388H296V340Q296 328 306 328Q316 328 316 340V376H322Q326 376 326 372V358Q326 352 332 352Q338 352 338 358V374Q338 386 326 386H316V442Z", color: 0x2F7549),
             Piece(d: "M150 452Q156 422 184 424Q212 420 222 452Z", color: 0xC24F2F),
             Piece(d: "M-20 446C80 424 180 466 280 446S380 436 410 444V520H-20Z", color: 0x7A3A1C)]
        case .reef:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xCFF0F4, outline: false),
             Piece(d: "M-20 206C40 192 80 218 140 206S240 194 300 206S370 214 410 204V520H-20Z", color: 0x8FD6E3),
             Piece(d: "M-20 300C70 284 130 316 220 300S350 288 410 302V520H-20Z", color: 0x4FB3CF),
             Piece(d: "M70 262C92 232 136 232 160 256L188 236V290L160 270C136 294 92 294 70 262Z", color: 0xF2553D),
             Piece(d: "M112 240Q122 262 112 285H124Q134 262 124 240Z", color: 0xFFFFFF, outline: false),
             Piece(d: "E90 258 5 5 0", color: 0x1D1D1F, outline: false),
             Piece(d: "M330 330C314 308 282 308 264 326L244 312V350L264 336C282 354 314 354 330 330Z", color: 0xFFC94A),
             Piece(d: "E316 327 4 4 0", color: 0x1D1D1F, outline: false),
             Piece(d: "E44 236 8 8 0E56 214 5 5 0E352 300 7 7 0E362 280 4 4 0", color: 0xFFFFFF),
             Piece(d: "M300 480C276 440 312 420 296 380C292 364 306 360 310 374C324 414 296 434 324 480ZM336 480C324 450 352 430 340 398C338 384 350 382 354 394C364 428 340 446 358 480Z", color: 0x3E8E5A),
             Piece(d: "M58 474V430Q36 428 34 404Q34 394 42 394Q50 394 50 404Q50 412 58 412V376Q58 366 67 366Q76 366 76 376V398Q88 396 88 382Q88 372 96 372Q104 372 104 382Q104 412 76 416V474Z", color: 0xE4456F),
             Piece(d: "M-20 440C80 414 160 452 250 434S370 424 410 438V520H-20Z", color: 0xF7D79A),
             Piece(d: "M196 402L206 422L228 424L212 440L218 462L198 450L178 462L183 440L166 426L188 422Z", color: 0xE88A12),
             Piece(d: "M-20 466C90 450 230 482 410 458V520H-20Z", color: 0x14506B)]
        case .winter:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xDCEBF8, outline: false),
             Piece(d: "E92 204 30 30 0", color: 0xFFC94A),
             Piece(d: "M-20 330L60 236L118 292L214 172L290 262L334 220L410 306V520H-20Z", color: 0x7FA3CC),
             Piece(d: "M214 172L250 215L232 210L220 226L204 208L180 214ZM60 236L82 257L66 256L54 266L40 260ZM334 220L356 245L340 242L326 252L314 239Z", color: 0xFFFFFF),
             Piece(d: "M-20 346C70 306 160 350 250 326S360 312 410 330V520H-20Z", color: 0xB7CEE8),
             Piece(d: tree(52, 400, 104), color: 0x2F6B62),
             Piece(d: tree(98, 408, 72), color: 0x3E8E7A),
             Piece(d: tree(352, 404, 112), color: 0x2F6B62),
             Piece(d: "M258 330V304H276V346Z", color: 0x7D3A24),
             Piece(d: "M168 372H284V432H168Z", color: 0xC24F2F),
             Piece(d: "M152 378L226 312L300 378Z", color: 0xF4FAFF),
             Piece(d: "M186 388H212V410H186ZM240 388H264V432H240Z", color: 0xFFC94A),
             Piece(d: "M-20 416C80 388 170 440 270 420S370 404 410 416V520H-20Z", color: 0xEEF5FC),
             Piece(d: "E118 436 22 21 0E118 402 15 15 0", color: 0xFFFFFF),
             Piece(d: "M104 412Q118 420 132 412V419Q118 427 104 419ZM107 390H129V386H124V370H112V386H107Z", color: 0xF2553D),
             Piece(d: "E113 401 2 2 0E123 401 2 2 0", color: 0x1D1D1F, outline: false),
             Piece(d: "M-20 462C90 440 240 474 410 452V520H-20Z", color: 0x2C4A7C)]
        case .space:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xE3D8F8, outline: false),
             Piece(d: "M40 186L45 198L58 199L48 207L51 220L40 213L29 220L32 207L22 199L35 198ZM186 152L190 161L200 162L192 168L195 178L186 173L177 178L180 168L172 162L182 161ZM348 300L352 310L363 311L354 318L357 329L348 323L339 329L342 318L333 311L344 310ZM152 306L155 313L163 314L157 319L159 327L152 323L145 327L147 319L141 314L149 313Z", color: 0xFFC94A),
             Piece(d: "E296 212 44 44 0", color: 0xF08A5D),
             Piece(d: "M258 192Q296 204 334 190Q338 198 340 206Q296 220 252 208Q254 198 258 192Z", color: 0xD9643C, outline: false),
             Piece(d: "M254 224C214 246 214 262 250 258C300 252 366 214 376 190C380 176 362 178 338 188C362 184 362 194 336 210C300 232 260 246 244 242C238 240 242 234 254 224Z", color: 0x7B5FC0),
             Piece(d: "E70 292 25 25 0", color: 0x5FB8B2),
             Piece(d: "E62 284 6 5 0E80 298 8 6 0E64 304 4 3 0", color: 0x3D918C, outline: false),
             Piece(d: "M-20 392C70 344 150 372 230 380S350 352 410 370V520H-20Z", color: 0xB7A3E0),
             Piece(d: "M178 372L150 402V424L180 408ZM234 372L262 402V424L232 408Z", color: 0xF2553D),
             Piece(d: "M192 412H220L206 452Z", color: 0xFFC94A),
             Piece(d: "M206 262C240 296 244 356 230 414H182C168 356 172 296 206 262Z", color: 0xFFFFFF),
             Piece(d: "M206 262C220 276 229 292 234 310H178C183 292 192 276 206 262Z", color: 0xF2553D),
             Piece(d: "E206 342 15 15 0", color: 0x2F6FDE),
             Piece(d: "M-20 430C80 404 170 450 270 428S370 416 410 428V520H-20Z", color: 0x8C74C8),
             Piece(d: "E72 446 24 7 0E318 444 30 8 0", color: 0x6B52A8, outline: false),
             Piece(d: "M-20 464C100 446 250 478 410 456V520H-20Z", color: 0x3B2A70)]
        case .balloons:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xD3ECFA, outline: false),
             Piece(d: "M20 236Q20 218 38 220Q44 200 64 206Q84 196 90 216Q108 216 106 236ZM236 330Q236 314 252 316Q258 300 276 306Q292 298 298 314Q314 314 312 330Z", color: 0xFFFFFF),
             Piece(d: "M-20 366C60 318 140 350 210 340S340 306 410 340V520H-20Z", color: 0x9ACB7C),
             Piece(d: "M148 160C102 160 76 194 76 230C76 268 112 296 130 318H166C184 296 220 268 220 230C220 194 194 160 148 160Z", color: 0xF2553D),
             Piece(d: "M148 160C124 160 114 194 114 230C114 268 132 296 139 318H157C164 296 182 268 182 230C182 194 172 160 148 160Z", color: 0xFFC94A),
             Piece(d: "M134 334H162V356Q162 362 156 362H140Q134 362 134 356Z", color: 0x8F4A1C),
             Piece(d: "M131 318H135L138 334H134ZM161 318H165L162 334H158Z", color: 0x8F4A1C, outline: false),
             Piece(d: "M314 190C284 190 266 212 266 236C266 262 290 280 302 296H326C338 280 362 262 362 236C362 212 344 190 314 190Z", color: 0x159A94),
             Piece(d: "M267 228H361Q363 242 357 252H271Q265 242 267 228Z", color: 0xFFFFFF, outline: false),
             Piece(d: "M304 306H324V320Q324 325 319 325H309Q304 325 304 320Z", color: 0x8F4A1C),
             Piece(d: "M302 296H305L307 306H304ZM323 296H326L324 306H321Z", color: 0x8F4A1C, outline: false),
             Piece(d: "M-20 404C80 372 180 424 270 392S370 376 410 388V520H-20Z", color: 0x5FA65A),
             Piece(d: "M196 402L264 392L276 520H150Z", color: 0xFFE08A, outline: false),
             Piece(d: tree(48, 430, 66), color: 0x2F6B3F),
             Piece(d: tree(340, 428, 78), color: 0x2F6B3F),
             Piece(d: "M-20 440C80 420 190 462 290 438S380 430 410 436V520H-20Z", color: 0x3E8447),
             Piece(d: "M-20 468C100 450 250 480 410 460V520H-20Z", color: 0x1F5230)]
        default:
            [Piece(d: "M-20 -400H410V520H-20Z", color: 0xD8EEF8, outline: false),
             Piece(d: circle(298, 192, 32), color: 0xFFC94A),
             Piece(d: "M-20 280L70 176L128 240L206 164L300 250L346 206L410 280V520H-20Z", color: 0x8FB8D8),
             Piece(d: "M-20 330C60 268 130 288 190 310S320 268 410 304V520H-20Z", color: 0xF7A08C),
             Piece(d: "M-20 392C70 340 150 380 230 360S340 332 410 370V520H-20Z", color: 0xF2553D),
             Piece(d: tree(70, 376, 60), color: 0x7D1F10),
             Piece(d: tree(112, 380, 44), color: 0x7D1F10),
             Piece(d: "M-20 456C90 406 200 456 280 432S370 416 410 426V520H-20Z", color: 0x159A94),
             Piece(d: tree(312, 444, 80), color: 0x0B4B4A),
             Piece(d: tree(356, 440, 58), color: 0x0B4B4A),
             Piece(d: "M146 470L166 432H222L242 470Z", color: 0xFFC94A),
             Piece(d: "M-20 470C100 450 250 480 410 458V520H-20Z", color: 0x0B4B4A)]
        }
    }
}
