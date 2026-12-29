import SwiftUI

/// First start: log in as employee or as manager.
struct PairScreen: View {
    var done: (Login) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer()
                Image("Tree").resizable().scaledToFit().frame(height: 140)
                Text("Grow Your Proof").font(.largeTitle.bold())
                Text("Who are you?").foregroundStyle(.secondary)
                Spacer()
                NavigationLink { EmployeeLogin(done: done) } label: { choice("Employee", "Scan and give stamps") }
                    .buttonStyle(.borderedProminent)
                NavigationLink { ManagerLogin(done: done) } label: { choice("Manager", "See everything and change the card") }
                    .buttonStyle(.bordered)
            }
            .padding(24)
        }
    }

    private func choice(_ title: String, _ text: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.title3.bold())
            Text(text).font(.footnote)
        }
        .frame(maxWidth: .infinity, minHeight: 52)
    }
}

/// Looks up the business name, which also checks that the card exists.
private func finish(_ login: Login) async throws -> Login {
    var login = login
    if login.isOwner { _ = try await Api.overview(login) }
    login.business = try await Api.business(cardId: login.cardId)
    return login
}

struct EmployeeLogin: View {
    var done: (Login) -> Void
    @State private var scanning = true
    @State private var message = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("Ask your manager for the employee code and point the camera at it.")
                .multilineTextAlignment(.center)
            CameraView(active: scanning) { code in
                scanning = false
                pair(code)
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            Text(message).foregroundStyle(.red).multilineTextAlignment(.center)
            if !scanning && !message.isEmpty {
                Button("Try again") {
                    message = ""
                    scanning = true
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding(24)
        .navigationTitle("Employee")
    }

    private func pair(_ code: String) {
        guard let login = Login(code: code), !login.isOwner else {
            message = "That is not an employee code from Grow Your Proof."
            return
        }
        Task {
            do { done(try await finish(login)) } catch { message = error.localizedDescription }
        }
    }
}

struct ManagerLogin: View {
    var done: (Login) -> Void
    @State private var email = ""
    @State private var message = ""
    @State private var sent = false

    var body: some View {
        Form {
            Section("1. Get your private link") {
                TextField("Your email address", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Email me my link", action: mail).disabled(email.isEmpty)
                if sent { Text("If we know this address, the mail is on its way.").foregroundStyle(.secondary) }
            }
            Section("2. Copy the link in the mail, then paste it here") {
                Text("Press and hold the link in the mail and choose Copy.").foregroundStyle(.secondary)
                PasteButton(payloadType: String.self) { strings in
                    Task { @MainActor in pair(strings.first ?? "") }
                }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.red) }
        }
        .navigationTitle("Manager")
    }

    private func mail() {
        message = ""
        Task {
            do {
                try await Api.mailLink(to: email)
                sent = true
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func pair(_ link: String) {
        message = ""
        guard let login = Login(code: link), login.isOwner else {
            message = "That is not the link from your mail."
            return
        }
        Task {
            do { done(try await finish(login)) } catch { message = error.localizedDescription }
        }
    }
}
