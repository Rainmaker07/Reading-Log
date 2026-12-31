import SwiftUI

/// What plays for a cheer or a nudge, for the one who sends it and the one who gets it:
/// the receiver's animal jumps for joy, or a book flies over from the sender and bumps it.
struct Moment: Identifiable {
    let id = UUID()
    let isNudge: Bool
    let sender: Profile
    let receiver: Profile
    /// Sent to you, rather than by you.
    var isIncoming = false
}

struct MomentView: View {
    let moment: Moment
    let today: Date
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    /// How long the movement takes, and how long the card stays.
    private static let movement = 1.6, stay = 2.4

    private var banner: String {
        if moment.isIncoming {
            return moment.isNudge ? "\(moment.sender.name) nudged you 📚" : "\(moment.sender.name) cheered you! 👏"
        }
        return moment.isNudge ? "\(moment.receiver.name) has been nudged 📚" : "Hooray, \(moment.receiver.name)! 👏"
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            TimelineView(.animation) { context in
                stage(reduceMotion ? 1 : min(1, max(0, context.date.timeIntervalSince(start) / Self.movement)))
            }
            .frame(width: 300, height: 330)
            .background(Color.sun, in: .rect(cornerRadius: 30))
        }
        .foregroundStyle(Color.ink)
        .environment(\.colorScheme, .light)
        .contentShape(.rect)
        .onTapGesture(perform: done)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(banner)
        .accessibilityAddTraits([.isButton, .isModal])
        .accessibilityAction(.default, done)
        .task {
            AccessibilityNotification.Announcement(banner).post()
            try? await Task.sleep(for: .seconds(Self.stay))
            if !Task.isCancelled { done() }
        }
    }

    /// Everything at a moment `t`, from 0 to 1.
    private func stage(_ t: Double) -> some View {
        let shake: Double = moment.isNudge && t > 0.45 && t < 0.85 ? sin((t - 0.45) * 50) * 12 * (0.85 - t) / 0.4 : 0
        let jumping = !moment.isNudge && t > 0.1 && t < 0.8
        let jump: Double = jumping ? abs(sin((t - 0.1) * .pi * 2 / 0.7)) * 55 : 0
        let tilt: Double = moment.isNudge ? shake : (jumping ? sin(t * 14) * 5 : 0)
        return ZStack {
            Portrait(profile: moment.sender, today: today, height: 130).position(x: 85, y: 150)
            Portrait(profile: moment.receiver, today: today, height: 130)
                .rotationEffect(.degrees(tilt))
                .position(x: 215 + shake, y: 150 - jump)
            Text(moment.isIncoming ? moment.sender.name : "You").font(.subheadline.bold()).lineLimit(1)
                .frame(width: 130).position(x: 85, y: 235)
            Text(moment.isIncoming ? "You" : moment.receiver.name).font(.subheadline.bold()).lineLimit(1).frame(width: 130).position(x: 215, y: 235)
            if moment.isNudge { book(t) } else { hearts(t) }
            let from = moment.isNudge ? 0.5 : 0.35
            if t > from {
                Text(banner).font(.headline).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.horizontal, 18).padding(.vertical, 11)
                    .background(Color.ink, in: .capsule)
                    .frame(maxWidth: 280)
                    .scaleEffect(pop((t - from) * 5))
                    .position(x: 150, y: 285)
            }
        }
    }

    private func hearts(_ t: Double) -> some View {
        ForEach(0..<8, id: \.self) { i in
            let p: Double = (t - 0.2 - Double(i) * 0.05) * 1.6
            if p > 0, p < 1 {
                let angle: Double = Double(i) / 8 * .pi * 2
                Text(i % 2 == 0 ? "✨" : "❤️").font(.system(size: 22))
                    .scaleEffect(1 - p * 0.6)
                    .position(x: 215 + cos(angle) * 95 * ease(p), y: 135 + sin(angle) * 105 * ease(p))
            }
        }
    }

    @ViewBuilder private func book(_ t: Double) -> some View {
        if t <= 0.45 {
            let p: Double = t / 0.45
            Text("📕").font(.system(size: 46))
                .rotationEffect(.degrees(p * 720))
                .position(x: 85 + 130 * p, y: 150 - 120 * sin(p * .pi) - 20 * p)
        } else {
            Text("📕").font(.system(size: 40))
                .rotationEffect(.degrees(-15))
                .position(x: 215, y: 80 - ease((t - 0.45) * 3) * 25)
            let q: Double = (t - 0.45) * 3
            if q < 1 {
                ForEach(0..<6, id: \.self) { i in
                    let angle: Double = Double(i) / 6 * .pi * 2
                    Text("✨").font(.system(size: 18))
                        .position(x: 215 + cos(angle) * 70 * q, y: 110 + sin(angle) * 60 * q)
                }
            }
        }
    }

    private func ease(_ t: Double) -> Double { 1 - pow(1 - min(1, max(0, t)), 3) }

    /// Grows a little past full size, then settles.
    private func pop(_ t: Double) -> Double {
        let t = min(1, max(0, t))
        return t < 0.7 ? t / 0.7 * 1.15 : 1.15 - (t - 0.7) / 0.3 * 0.15
    }
}
