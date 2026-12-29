import SwiftUI

/// A short burst of falling paper for a full card.
struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    private let colors: [Color] = [.brand, .green, .yellow, .orange, .pink, .blue]

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSince(start)
                    for i in 0..<140 {
                        // Fixed "random" numbers per piece, so it falls smoothly.
                        func random(_ seed: Double) -> Double { abs(sin(Double(i) * seed) * 43758.5453).truncatingRemainder(dividingBy: 1) }
                        let x = random(12.9898) * size.width + sin(time * 3 + Double(i)) * 18
                        let y = -20 - random(78.233) * size.height * 0.6 + time * (260 + random(39.425) * 260)
                        var piece = context
                        piece.translateBy(x: x, y: y)
                        piece.rotate(by: .radians(time * (2 + random(93.989) * 6)))
                        piece.fill(Path(CGRect(x: -5, y: -3, width: 10, height: 6)), with: .color(colors[i % colors.count]))
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
