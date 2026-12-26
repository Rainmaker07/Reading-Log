import SwiftUI

extension View {
    /// Bounces and throws confetti each time `count` goes up.
    func celebrates(_ count: Int) -> some View { modifier(Celebration(count: count)) }
}

private struct Celebration: ViewModifier {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var isBig = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isBig ? 1.06 : 1, anchor: .bottom)
            .overlay {
                if let start { Confetti(start: start).allowsHitTesting(false).accessibilityHidden(true) }
            }
            .task(id: count) {
                guard count > 0, !reduceMotion else { return }
                // A sheet that logged it needs a moment to get out of the way.
                try? await Task.sleep(for: .seconds(0.4))
                guard !Task.isCancelled else { return }
                start = Date()
                withAnimation(.spring(duration: 0.25)) { isBig = true }
                try? await Task.sleep(for: .seconds(0.25))
                withAnimation(.bouncy(duration: 0.6, extraBounce: 0.2)) { isBig = false }
                try? await Task.sleep(for: .seconds(Confetti.length))
                if !Task.isCancelled { start = nil }
            }
    }
}

private struct Confetti: View {
    static let length = 2.4
    let start: Date

    private struct Bit {
        var angle = Double.random(in: -2.7 ... -0.45)
        var speed = Double.random(in: 0.5...1.15)
        var spin = Double.random(in: -9...9)
        var size = CGFloat.random(in: 7...13)
        var color = CoverColor.allCases.randomElement()?.color ?? .sun
    }
    @State private var bits = (0..<70).map { _ in Bit() }

    var body: some View {
        TimelineView(.animation) { time in
            let t = time.date.timeIntervalSince(start)
            Canvas { context, size in
                context.opacity = min(1, max(0, (Self.length - t) / 0.6))
                for bit in bits {
                    // Thrown up from the middle, then pulled down again.
                    let across: Double = cos(bit.angle) * bit.speed * t * 0.45
                    let down: Double = (sin(bit.angle) * bit.speed * t + 0.55 * t * t) * 0.6
                    let x: CGFloat = size.width * CGFloat(0.5 + across)
                    let y: CGFloat = size.height * CGFloat(0.6 + down)
                    var piece = context
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(bit.spin * t))
                    piece.fill(Path(CGRect(x: -bit.size / 2, y: -bit.size / 4, width: bit.size, height: bit.size / 2)), with: .color(bit.color))
                }
            }
        }
    }
}
