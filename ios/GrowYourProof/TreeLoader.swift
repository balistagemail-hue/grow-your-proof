import SwiftUI

/// Shown while a page is loading: the stamp cards slide in behind the tree one by one, as on the start screen.
struct TreeLoader: View {
    var body: some View {
        CardsBehindTree(repeats: true)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel("Loading")
    }
}

extension View {
    /// Puts the loader over the whole page. Not as an overlay: an empty list is narrow, and the loader would be squeezed into it.
    func treeLoader(_ loading: Bool) -> some View {
        ZStack {
            opacity(loading ? 0 : 1)
            if loading { TreeLoader().transition(.opacity) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: 0.35), value: loading)
    }
}
