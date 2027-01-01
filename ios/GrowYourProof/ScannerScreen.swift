import SwiftUI

/// Scan a customer, then give stamps or the reward.
struct ScannerScreen: View {
    let login: Login
    var signOut: () -> Void

    @State private var token: String?
    @State private var result: ScanResult?
    @State private var design: CardDesign?
    @State private var lastAction = "look"
    @State private var undone = false
    @State private var amount = 1
    @State private var busy = false
    @State private var message = ""
    @State private var confirmSignOut = false
    @State private var party = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if token == nil {
                        VStack(spacing: 4) {
                            Text("Scan the customer’s card").font(.title2.bold())
                            Text("Then choose how many stamps.").foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.center)
                        CameraView(active: token == nil) { code in
                            withAnimation(.snappy) { token = code }
                            // The poster on the counter is for customers.
                            if code.contains("/app/join.html") {
                                message = "This is the poster. Scan the card on the customer’s phone."
                            } else {
                                send("look")
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                    } else if let result {
                        if let design { StampCard(design: design, stamps: result.stamps, customer: result.name).transition(.scale(scale: 0.8).combined(with: .opacity)) }
                        card(result)
                    }
                    if busy { ProgressView() }
                    if !message.isEmpty {
                        Text(message).foregroundStyle(.red).multilineTextAlignment(.center)
                    }
                    if token != nil && !busy {
                        Button(result == nil ? "Scan again" : "Scan next customer", action: reset).buttonStyle(.bordered).controlSize(.large)
                    }
                }
                .padding()
            }
            .overlay {
                if party {
                    Confetti().task {
                        try? await Task.sleep(for: .seconds(3.5))
                        party = false
                    }
                }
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
            if full {
                Text("🎉 Card full!").font(.title.bold())
                Text("Free reward: \(r.reward)").font(.title3.bold()).foregroundStyle(Color.brand).multilineTextAlignment(.center)
                Button("Reward given") { send("redeem") }.buttonStyle(.borderedProminent).controlSize(.large)
            } else if lastAction == "look" {
                Text(undone ? "Stamps removed. Choose again." : "How many stamps?").font(.headline)
                HStack(spacing: 28) {
                    step("minus", "One stamp less", enabled: amount > 1) { amount -= 1 }
                    Text("\(amount)").font(.system(size: 56, weight: .bold)).monospacedDigit().frame(minWidth: 70)
                    step("plus", "One stamp more", enabled: amount < r.goal - r.stamps) { amount += 1 }
                }
                Button { send("add") } label: {
                    Text(amount == 1 ? "Give 1 stamp" : "Give \(amount) stamps")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
            } else {
                Text(lastAction == "add" ? "Stamps added ✓" : "New card started ✓")
                    .font(.headline)
            }
            if lastAction == "add" {
                Button { send("undo") } label: {
                    Label("Wrong number? Undo", systemImage: "arrow.uturn.backward")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered).controlSize(.large)
            }
        }
        .disabled(busy)
        .frame(maxWidth: .infinity)
        .padding()
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 20))
    }

    private func step(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 30, weight: .bold))
                .frame(width: 72, height: 72)
                .background(Color.brand.opacity(0.15), in: Circle())
                .contentShape(Circle())
        }
        .accessibilityLabel(label)
        .disabled(!enabled)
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
                withAnimation(.snappy) {
                    if let card = reply.card { design = card }
                    result = reply
                    // After an undo the employee chooses the right number straight away.
                    undone = action == "undo"
                    lastAction = undone ? "look" : action
                    if undone { amount = 1 }
                }
                message = reply.walletWarning ?? ""
                party = reply.stamps >= reply.goal && (action == "look" || action == "add")
                if action != "look" { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func reset() {
        withAnimation(.snappy) { token = nil }
        result = nil
        design = nil
        undone = false
        party = false
        message = ""
        amount = 1
        lastAction = "look"
    }
}
