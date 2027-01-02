import SwiftUI

/// The tree, with three stamp cards sliding in behind it one by one.
struct CardsBehindTree: View {
    /// While loading the cards keep coming, until the page is there.
    var repeats = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    // Positions are measured from the top left of a 1024 x 1175 drawing, then scaled to fit.
    var body: some View {
        GeometryReader { space in
            let scale = space.size.width / 1024
            ZStack {
                card("CardLeft", scale, width: 360, x: 270, y: 545, angle: -15, from: CGSize(width: -900, height: 0), order: 1)
                card("CardRight", scale, width: 360, x: 754, y: 545, angle: 15, from: CGSize(width: 900, height: 0), order: 2)
                card("CardTop", scale, width: 420, x: 512, y: 400, angle: 0, from: CGSize(width: 0, height: -1000), order: 3)
                Image("Tree").resizable().scaledToFit()
                    .frame(width: 640 * scale, height: 640 * scale)
                    .position(x: 512 * scale, y: 850 * scale)
            }
        }
        .aspectRatio(1024.0 / 1175.0, contentMode: .fit)
        .frame(maxWidth: 360)
        .accessibilityHidden(true)
        .task {
            if reduceMotion { return shown = 3 }
            shown = 0
            repeat {
                for next in 1...3 {
                    try? await Task.sleep(for: .milliseconds(next == 1 ? (repeats ? 150 : 300) : (repeats ? 350 : 450)))
                    withAnimation(.spring(duration: 0.6, bounce: 0.25)) { shown = next }
                }
                guard repeats else { return }
                try? await Task.sleep(for: .seconds(1.3))
                withAnimation(.easeIn(duration: 0.35)) { shown = 0 }
                try? await Task.sleep(for: .milliseconds(350))
            } while !Task.isCancelled
        }
    }

    private func card(_ name: String, _ scale: CGFloat, width: CGFloat, x: CGFloat, y: CGFloat, angle: Double, from: CGSize, order: Int) -> some View {
        let here = shown >= order
        return Image(name).resizable().scaledToFit()
            .frame(width: width * scale)
            .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
            .rotationEffect(.degrees(here ? angle : 0))
            .position(x: (x + (here ? 0 : from.width)) * scale, y: (y + (here ? 0 : from.height)) * scale)
            .opacity(here ? 1 : 0)
    }
}
