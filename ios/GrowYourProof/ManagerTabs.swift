import SwiftUI

struct ManagerTabs: View {
    let login: Login
    var signOut: () -> Void

    var body: some View {
        TabView {
            OverviewScreen(login: login, signOut: signOut)
                .tabItem { Label("Overview", systemImage: "chart.bar") }
            ScannerScreen(login: login, signOut: signOut)
                .tabItem { Label("Scan", systemImage: "qrcode.viewfinder") }
            CardScreen(login: login)
                .tabItem { Label("Card", systemImage: "paintpalette") }
        }
    }
}

/// Every employee has a code of their own. The manager switches the access on and off.
struct TeamScreen: View {
    let login: Login
    @State private var staff: [Employee] = []
    @State private var name = ""
    @State private var email = ""
    @State private var message = ""
    @State private var busy = false
    @State private var created: NewEmployee?

    var body: some View {
        List {
            Section("Add an employee") {
                TextField("Name", text: $name)
                TextField("Email address (optional)", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(busy ? "One moment…" : "Make a personal code", action: add)
                    .disabled(busy || name.isEmpty)
            }
            if !message.isEmpty { Text(message).foregroundStyle(.red) }
            if !staff.isEmpty {
                Section {
                    ForEach($staff) { $person in
                        Toggle(isOn: Binding(get: { person.on }, set: { setAccess($person, $0) })) {
                            Text(person.name)
                            Text(person.on ? "Access on" : "Access off").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .onDelete(perform: remove)
                } header: {
                    Text("Employees")
                } footer: {
                    Text("Switch someone off and they cannot give stamps. Switch them on again and the same code works. Swipe left to remove someone for good.")
                }
            }
        }
        .navigationTitle("Employees")
        .task { await load() }
        .alert("Employee code", isPresented: Binding(get: { created != nil }, set: { if !$0 { created = nil } }), presenting: created) { new in
            Button("Copy code") { UIPasteboard.general.string = new.code }
            Button("Done", role: .cancel) {}
        } message: { new in
            Text(new.code + (new.mailed ? "\n\nWe also emailed it to your employee." : "\n\nGive this to your employee now. It is shown only once."))
        }
    }

    private func load() async {
        do { staff = try await Api.overview(login).staff } catch { message = error.localizedDescription }
    }

    private func add() {
        busy = true
        message = ""
        Task {
            defer { busy = false }
            do {
                created = try await Api.addEmployee(name: name, email: email, login: login)
                name = ""
                email = ""
                await load()
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func setAccess(_ person: Binding<Employee>, _ on: Bool) {
        person.wrappedValue.on = on
        message = ""
        Task {
            do {
                try await Api.setAccess(person.wrappedValue.id, on: on, login: login)
            } catch {
                message = error.localizedDescription
                await load()
            }
        }
    }

    private func remove(_ offsets: IndexSet) {
        let ids = offsets.map { staff[$0].id }
        Task {
            do {
                for id in ids { try await Api.removeEmployee(id, login: login) }
            } catch {
                message = error.localizedDescription
            }
            await load()
        }
    }
}
