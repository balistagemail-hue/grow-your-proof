import SwiftUI
import WebKit

/// The card exactly as the customer sees it: drawn by our website, with the same font and QR code.
struct CardPreview: View {
    let design: CardDesign
    @State private var height: CGFloat = 0
    @State private var failed = false

    var body: some View {
        if failed {
            StampCard(design: design, stamps: 3, customer: "Your customer")
        } else {
            WebCard(design: design, height: $height, failed: $failed)
                .frame(height: max(height, 420))
                .overlay { if height == 0 { ProgressView() } }
                .accessibilityLabel("Example of the stamp card for \(design.business)")
        }
    }
}

private struct WebCard: UIViewRepresentable {
    let design: CardDesign
    @Binding var height: CGFloat
    @Binding var failed: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let setup = WKWebViewConfiguration()
        setup.userContentController.add(context.coordinator, name: "height")
        let web = WKWebView(frame: .zero, configuration: setup)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.isUserInteractionEnabled = false
        web.load(URLRequest(url: URL(string: "https://www.growyourproof.com/app/preview.html")!))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.show(in: web)
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "height")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: WebCard
        private var ready = false
        private var shown: CardDesign?

        init(_ parent: WebCard) { self.parent = parent }

        func show(in web: WKWebView) {
            guard ready, shown != parent.design, let data = try? JSONEncoder().encode(parent.design),
                  let design = try? JSONSerialization.jsonObject(with: data) else { return }
            shown = parent.design
            web.callAsyncJavaScript("show(design)", arguments: ["design": design], in: nil, in: .page) { _ in }
        }

        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            show(in: web)
        }

        func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { parent.failed = true }
        func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { parent.failed = true }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard ready, let value = message.body as? Double, value > 100 else { return }
            parent.height = value
        }
    }
}
