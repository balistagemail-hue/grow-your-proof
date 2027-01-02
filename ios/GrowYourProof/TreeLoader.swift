import SwiftUI

/// Shown while the numbers are on their way: a stamp card fills up, tap tap tap, and the tree looks over it.
struct TreeLoader: View {
    var text = "Getting your numbers…"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { clock in
            // Without motion: the finished picture, standing still.
            TreeFrame(time: reduceMotion ? 2.8 : clock.date.timeIntervalSince(start), text: text)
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

    private static let count = 8
    private static let beat = 0.3
    /// All stamps, a moment to enjoy the full card, and again.
    private static let round = 0.3 + Double(count) * beat + 0.9

    private var now: Double { time.truncatingRemainder(dividingBy: Self.round) }
    /// Seconds since stamp i hit the card. Negative: still on its way.
    private func age(_ i: Int) -> Double { now - 0.3 - Double(i) * Self.beat }
    /// 1 right at a hit, then quickly back to 0. The card and the tree feel every stamp.
    private var thump: Double {
        let last = (0..<Self.count).map(age).filter { $0 >= 0 }.min()
        return last.map { exp(-13 * $0) } ?? 0
    }
    private var fade: Double { min(1, max(0, (Self.round - now) / 0.3)) }

    var body: some View {
        VStack(spacing: 30) {
            ZStack(alignment: .bottom) {
                Image("Tree").resizable().scaledToFit().frame(width: 128, height: 128)
                    .scaleEffect(x: 1 + 0.03 * thump, y: 1 - 0.05 * thump, anchor: .bottom)
                    .rotationEffect(.degrees(2.5 * sin(time * 2.4)), anchor: .bottom)
                    .offset(y: -140 + 3 * thump)
                card.offset(y: 4 * thump).scaleEffect(1 - 0.012 * thump)
            }
            .frame(width: 280, height: 270, alignment: .bottom)
            Text(text).font(.headline).foregroundStyle(.secondary)
        }
    }

    private var card: some View {
        VStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { column in spot(row * 4 + column) }
                }
            }
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .padding(14)
        .background(Color.brand, in: RoundedRectangle(cornerRadius: 26))
        .compositingGroup() // one shadow for the whole card, not for every stamp
        .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
    }

    private func spot(_ i: Int) -> some View {
        let age = age(i)
        // It comes down large and fast, hits the card and shakes out.
        let falling = min(1, max(0, (age + 0.13) / 0.13))
        let size = age < 0 ? 2 - falling : 1 - 0.14 * exp(-12 * age) * cos(28 * age)
        let ring = min(1, max(0, age / 0.35))
        return ZStack {
            Circle().strokeBorder(Color.brand.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            Circle().stroke(Color.brand, lineWidth: 2).scaleEffect(1 + 0.45 * ring).opacity(age > 0 ? 0.5 * (1 - ring) : 0)
            Circle().fill(Color.brand)
                .overlay { Image(systemName: i == Self.count - 1 ? "star.fill" : "checkmark").font(.system(size: 19, weight: .heavy)).foregroundStyle(.white) }
                .scaleEffect(size)
                .rotationEffect(.degrees(i.isMultiple(of: 2) ? -8 : 8))
                .opacity(falling * fade)
        }
        .frame(width: 44, height: 44)
        .zIndex(age < 0.1 && age > -0.13 ? 1 : 0)
    }
}
