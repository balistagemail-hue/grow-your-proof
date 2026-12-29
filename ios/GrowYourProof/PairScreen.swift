import SwiftUI

/// First start: log in as employee or as manager.
struct PairScreen: View {
    var done: (Login) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer()
                CardsBehindTree()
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
    @State private var password = ""
    @State private var showPassword = false
    @State private var message = ""
    @State private var failed = false
    @State private var busy = false
    @FocusState private var field: Field?

    private enum Field { case email, password }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image("Tree").resizable().scaledToFit().frame(height: 110)
                Text("Welcome back").font(.title.bold())
                Text("Log in with the email address and password you received from us.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)

                box("envelope", focused: field == .email) {
                    TextField("Email address", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($field, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { field = .password }
                }
                box("lock", focused: field == .password) {
                    Group {
                        if showPassword { TextField("Password", text: $password) }
                        else { SecureField("Password", text: $password) }
                    }
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($field, equals: .password)
                    .submitLabel(.go)
                    .onSubmit(logIn)
                    Button { showPassword.toggle() } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye").foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                }

                if !message.isEmpty {
                    Text(message).font(.footnote).multilineTextAlignment(.center)
                        .foregroundStyle(failed ? Color.red : Color.brand)
                }

                Button(action: logIn) {
                    Text(busy ? "One moment…" : "Log in")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(busy || email.isEmpty || password.isEmpty)

                Button("Send me a new password", action: reset).disabled(busy)
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Manager")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A rounded input box with an icon, green while you type in it.
    private func box(_ icon: String, focused: Bool, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.brand).frame(width: 22)
            content()
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Color.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.brand.opacity(focused ? 1 : 0.25), lineWidth: focused ? 2 : 1))
    }

    private func logIn() {
        guard !busy, !email.isEmpty, !password.isEmpty else { return }
        busy = true
        message = ""
        Task {
            defer { busy = false }
            do {
                done(try await Api.logIn(email: email, password: password))
            } catch {
                failed = true
                message = error.localizedDescription
            }
        }
    }

    private func reset() {
        guard !email.isEmpty else {
            failed = true
            message = "Type your email address first."
            return
        }
        Task {
            do {
                try await Api.newPassword(for: email)
                failed = false
                message = "If this address can log in, a new password is on its way."
            } catch {
                failed = true
                message = error.localizedDescription
            }
        }
    }
}
