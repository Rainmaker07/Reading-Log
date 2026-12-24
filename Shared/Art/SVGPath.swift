import SwiftUI

/// Reads the small part of SVG path syntax the artwork uses (absolute M L H V C S Q Z),
/// plus E for an ellipse: centre x and y, radius x and y, then degrees.
enum SVGPath {
    static func parse(_ text: String) -> Path {
        var path = Path()
        var tokens: [String] = []
        var word = ""
        func flush() { if !word.isEmpty { tokens.append(word); word = "" } }
        for ch in text {
            if ch.isLetter { flush(); tokens.append(String(ch)) }
            else if ch == "-" { flush(); word = "-" }
            else if ch.isNumber || ch == "." { word.append(ch) }
            else { flush() }
        }
        flush()

        var i = 0
        var command = "M"
        var point = CGPoint.zero
        var control: CGPoint?
        func number() -> CGFloat {
            defer { i += 1 }
            return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0
        }
        func pair() -> CGPoint { let x = number(); return CGPoint(x: x, y: number()) }

        while i < tokens.count {
            if tokens[i].first?.isLetter == true { command = tokens[i]; i += 1 }
            var nextControl: CGPoint?
            switch command {
            case "M": point = pair(); path.move(to: point); command = "L"
            case "L": point = pair(); path.addLine(to: point)
            case "H": point.x = number(); path.addLine(to: point)
            case "V": point.y = number(); path.addLine(to: point)
            case "Q": let c = pair(); point = pair(); path.addQuadCurve(to: point, control: c)
            case "C":
                let a = pair(), b = pair(); point = pair()
                path.addCurve(to: point, control1: a, control2: b); nextControl = b
            case "S":
                let a = control.map { CGPoint(x: 2 * point.x - $0.x, y: 2 * point.y - $0.y) } ?? point
                let b = pair(); point = pair()
                path.addCurve(to: point, control1: a, control2: b); nextControl = b
            case "Z": path.closeSubpath()
            case "E":
                let center = pair(), radius = pair()
                path.addPath(ellipse(center.x, center.y, radius.x, radius.y, degrees: number()))
            default: i += 1
            }
            control = nextControl
        }
        return path
    }

    static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, degrees: CGFloat = 0) -> Path {
        let p = Path(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
        return p.applying(CGAffineTransform(translationX: x, y: y).rotated(by: degrees * .pi / 180))
    }
}
