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

struct EmployeeLogin: View {
    var done: (Login) -> Void
    @State private var code = ""
    @State private var message = ""
    @State private var busy = false
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image("Tree").resizable().scaledToFit().frame(height: 110)
                Text("Hi there").font(.title.bold())
                Text("Type your personal code. You only need it once.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                InputBox(icon: "person.badge.key", focused: focused) {
                    TextField("XXXXX-XXXXX", text: $code)
                        .font(.title3.monospaced())
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .submitLabel(.go)
                        .onSubmit(logIn)
                }
                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
                }
                Button(action: logIn) {
                    Text(busy ? "One moment…" : "Log in")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(busy || code.isEmpty)
                Text("No code yet? Ask your manager.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Employee")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func logIn() {
        guard !busy, !code.isEmpty else { return }
        busy = true
        message = ""
        Task {
            defer { busy = false }
            do { done(try await Api.logIn(code: code)) } catch { message = error.localizedDescription }
        }
    }
}

/// A rounded input box with an icon, green while you type in it.
struct InputBox<Content: View>: View {
    let icon: String
    let focused: Bool
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.brand).frame(width: 26)
            content
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Color.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.brand.opacity(focused ? 1 : 0.25), lineWidth: focused ? 2 : 1))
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

                InputBox(icon: "envelope", focused: field == .email) {
                    TextField("Email address", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($field, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { field = .password }
                }
                InputBox(icon: "lock", focused: field == .password) {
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
