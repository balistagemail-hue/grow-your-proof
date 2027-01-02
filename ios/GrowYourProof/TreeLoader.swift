import SwiftUI

/// Shown while the numbers are on their way: the tree sways and stamps pop up around it.
struct TreeLoader: View {
    var text = "Getting your numbers…"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { clock in
            // Without motion: the finished picture, standing still.
            TreeFrame(time: reduceMotion ? 2.2 : clock.date.timeIntervalSince(start), text: text)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// The drawing at one moment, in seconds.
struct TreeFrame: View {
    let time: Double
    let text: String

    /// Where each stamp appears, from left to right over the tree.
    private static let stamps: [(name: String, x: CGFloat, y: CGFloat, turn: Double)] = [
        ("stamp-cup", -112, 6, -12), ("stamp-croissant", -84, -84, -8), ("stamp-flower", 0, -128, 0),
        ("stamp-scissors", 84, -84, 8), ("stamp-gift", 112, 6, 12),
    ]
    private static let round = 3.6

    var body: some View {
        VStack(spacing: 26) {
            ZStack {
                Circle().fill(Color.brand.opacity(0.08)).frame(width: 210, height: 210)
                    .scaleEffect(1 + 0.03 * sin(time * 2.4))
                ForEach(Array(Self.stamps.enumerated()), id: \.offset) { i, stamp in
                    let size = pop(i)
                    Image(stamp.name).resizable().scaledToFit().frame(width: 46, height: 46)
                        .rotationEffect(.degrees(stamp.turn))
                        .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
                        // Never exactly 0: a picture without a size can spoil the whole drawing.
                        .scaleEffect(max(size, 0.01)).opacity(min(1, size * 1.5))
                        .offset(x: stamp.x, y: stamp.y)
                }
                Ellipse().fill(.black.opacity(0.10)).frame(width: 92, height: 14).blur(radius: 4).offset(y: 78)
                Image("Tree").resizable().scaledToFit().frame(width: 150, height: 150)
                    .scaleEffect(x: 1 - 0.018 * sin(time * 4.8), y: 1 + 0.025 * sin(time * 4.8), anchor: .bottom)
                    .rotationEffect(.degrees(3.5 * sin(time * 2.4)), anchor: .bottom)
            }
            .frame(width: 290, height: 290)
            Text(text).font(.headline).foregroundStyle(.secondary)
        }
    }

    /// 0 is gone, 1 is there. One by one they pop up with a small bounce, then leave together.
    private func pop(_ i: Int) -> Double {
        let now = time.truncatingRemainder(dividingBy: Self.round) - 0.25 - Double(i) * 0.28
        guard now > 0 else { return 0 }
        let left = Self.round - time.truncatingRemainder(dividingBy: Self.round)
        if left < 0.35 { return left / 0.35 }
        return 1 - exp(-7 * now) * cos(11 * now)
    }
}
