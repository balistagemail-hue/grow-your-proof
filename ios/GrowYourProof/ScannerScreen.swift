import SwiftUI

/// Scan a customer, then give stamps or the reward.
struct ScannerScreen: View {
    let login: Login
    var signOut: () -> Void

    @State private var token: String?
    @State private var result: ScanResult?
    @State private var lastAction = "look"
    @State private var amount = 1
    @State private var busy = false
    @State private var message = ""
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    CameraView(active: token == nil) { code in
                        token = code
                        send("look")
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                    if let result {
                        card(result)
                    } else if token == nil {
                        Text("Point the camera at the customer’s QR code.").foregroundStyle(.secondary)
                    }
                    if busy { ProgressView() }
                    if !message.isEmpty {
                        Text(message).foregroundStyle(.red).multilineTextAlignment(.center)
                    }
                    if token != nil && !busy {
                        Button("Scan next customer", action: reset).buttonStyle(.bordered).controlSize(.large)
                    }
                }
                .padding()
            }
            .navigationTitle(login.business)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Sign out") { confirmSignOut = true }
            }
            .confirmationDialog("Sign out of \(login.business)?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive, action: signOut)
            }
        }
    }

    @ViewBuilder private func card(_ r: ScanResult) -> some View {
        let full = r.stamps >= r.goal
        VStack(spacing: 12) {
            Text(r.name).font(.title2.bold())
            Text("\(r.stamps)/\(r.goal)").font(.system(size: 52, weight: .heavy)).foregroundStyle(Color.brand)
            if full {
                Text("Full! Give them: \(r.reward)").font(.headline).multilineTextAlignment(.center)
                Button("Reward given") { send("redeem") }.buttonStyle(.borderedProminent).controlSize(.large)
            } else if lastAction == "look" {
                Stepper("Stamps: \(amount)", value: $amount, in: 1...max(1, r.goal - r.stamps))
                Button(amount == 1 ? "Give 1 stamp" : "Give \(amount) stamps") { send("add") }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            } else {
                Text(lastAction == "add" ? "Stamps added ✓" : lastAction == "redeem" ? "New card started ✓" : "Stamps removed")
                    .font(.headline)
            }
            if lastAction == "add" {
                Button("Undo") { send("undo") }
            }
        }
        .disabled(busy)
        .frame(maxWidth: .infinity)
        .padding()
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 20))
    }

    private func send(_ action: String) {
        guard let token, !busy else { return }
        busy = true
        message = ""
        Task {
            defer { busy = false }
            do {
                let reply = try await Api.scan(token, action: action, count: amount, login: login)
                // The customer may have been dismissed while we waited.
                guard self.token == token else { return }
                result = reply
                lastAction = action
                message = reply.walletWarning ?? ""
                if action != "look" { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func reset() {
        token = nil
        result = nil
        message = ""
        amount = 1
        lastAction = "look"
    }
}
