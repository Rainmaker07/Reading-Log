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
        for piece in Landscape.of(companion) {
            if painted {
                context.fill(piece.path, with: .color(Color(hex: piece.color)))
            } else if piece.isOutlined {
                context.fill(piece.path, with: .color(.white))
                context.stroke(piece.path, with: .color(Color(hex: 0xA9A39A)),
                               style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 7]))
            }
        }
    }
}
