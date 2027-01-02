import SwiftUI

/// Shown while a page is loading: the stamp cards slide in behind the tree one by one, as on the start screen.
struct TreeLoader: View {
    var text = "Getting your numbers…"

    var body: some View {
        VStack(spacing: 20) {
            CardsBehindTree(repeats: true).frame(maxWidth: 290)
            Text(text).font(.headline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}
