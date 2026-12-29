import SwiftUI

/// First start: scan the employee code from the dashboard once.
struct PairScreen: View {
    var done: (Login) -> Void
    @State private var scanning = false
    @State private var message = ""

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image("Tree").resizable().scaledToFit().frame(height: 140)
            Text("Grow Your Proof").font(.largeTitle.bold())
            Text("Scan stamp cards at your counter.\nTo start, open your dashboard on a computer, choose “Employee scanner” and scan the code shown there.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if scanning {
                CameraView(active: true) { code in
                    scanning = false
                    pair(code)
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 20))
            }
            Text(message).foregroundStyle(.red).multilineTextAlignment(.center)
            Spacer()
            Button(scanning ? "Cancel" : "Scan employee code") {
                message = ""
                scanning.toggle()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
    }

    private func pair(_ code: String) {
        guard var login = Login(code: code) else {
            message = "That is not an employee code from Grow Your Proof."
            return
        }
        Task {
            do {
                login.business = try await Api.business(cardId: login.cardId)
                done(login)
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
