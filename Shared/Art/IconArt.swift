import SwiftUI

/// One shape of an icon. A liquid shape fills from the bottom up.
struct IconLayer {
    let path: Path
    /// An RGB colour, or -1 for the icon's own tint.
    let fill: Int?
    let stroke: Int?
    let width: CGFloat
    let liquid: Bool

    init(_ d: String, _ fill: Int?, _ stroke: Int?, _ width: CGFloat, liquid: Bool = false) {
        path = SVGPath.parse(d)
        self.fill = fill
        self.stroke = stroke
        self.width = width
        self.liquid = liquid
    }
}

/// An outlined drawing in the app's style, as used for challenges, badges and genres.
struct IconArt: View {
    var layers: [IconLayer]
    var fraction = 1.0
    var tint = Color.sun

    var body: some View {
        Canvas { context, size in
            let k = min(size.width, size.height) / 96
            context.scaleBy(x: k, y: k)
            for layer in layers {
                if layer.liquid {
                    var inside = context
                    inside.clip(to: layer.path)
                    inside.fill(surface(in: layer.path.boundingRect), with: .color(tint))
                    continue
                }
                if let fill = layer.fill { context.fill(layer.path, with: .color(colour(fill))) }
                if let stroke = layer.stroke {
                    context.stroke(layer.path, with: .color(colour(stroke)),
                                   style: StrokeStyle(lineWidth: layer.width, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func colour(_ value: Int) -> Color { value < 0 ? tint : Color(hex: UInt32(value)) }

    private func surface(in box: CGRect) -> Path {
        guard fraction > 0 else { return Path() }
        let y = box.maxY - box.height * min(1, fraction)
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        for i in 0..<4 {
            let x = CGFloat(i) * 24
            path.addQuadCurve(to: CGPoint(x: x + 24, y: y), control: CGPoint(x: x + 12, y: y + (i % 2 == 0 ? -4 : 4)))
        }
        path.addLine(to: CGPoint(x: 96, y: 96))
        path.addLine(to: CGPoint(x: 0, y: 96))
        path.closeSubpath()
        return path
    }
}

/// A ribbon medal with a picture in it, grey until it is earned.
struct Medal: View {
    var picture: [IconLayer]
    var color: Color
    var isEarned = true

    var body: some View {
        ZStack {
            IconArt(layers: isEarned ? Icons.medal : Icons.lockedMedal, tint: color)
            IconArt(layers: picture).grayscale(isEarned ? 0 : 1).opacity(isEarned ? 1 : 0.55)
            if isEarned { IconArt(layers: Icons.sparkle) }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
