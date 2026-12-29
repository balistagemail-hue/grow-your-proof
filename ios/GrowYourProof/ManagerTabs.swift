import CoreImage.CIFilterBuiltins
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

struct OverviewScreen: View {
    let login: Login
    var signOut: () -> Void
    @State private var data: Overview?
    @State private var message = ""
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            List {
                if !message.isEmpty { Text(message).foregroundStyle(.red) }
                if let data {
                    if data.paused { Text("This card is paused.").foregroundStyle(.red) }
                    Section {
                        LabeledContent("Customers", value: "\(data.stats.customers)")
                        LabeledContent("Came back", value: "\(data.stats.returning)")
                        LabeledContent("Stamps given", value: "\(data.stats.stamps)")
                        LabeledContent("Rewards given", value: "\(data.stats.rewards)")
                    }
                    people("Regulars", data.regulars)
                    people("Not seen for a month", data.quiet)
                    Section {
                        NavigationLink("Show employee code") { EmployeeCode(login: login, staffKey: data.staffKey) }
                    }
                } else if message.isEmpty {
                    ProgressView()
                }
            }
            .navigationTitle(login.business)
            .toolbar { Button("Sign out") { confirmSignOut = true } }
            .confirmationDialog("Sign out of \(login.business)?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive, action: signOut)
            }
            .refreshable { await load() }
            .task { await load() }
        }
    }

    @ViewBuilder private func people(_ title: String, _ list: [Person]) -> some View {
        if !list.isEmpty {
            Section(title) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, person in
                    LabeledContent(person.name, value: "\(person.stamps) stamps")
                }
            }
        }
    }

    private func load() async {
        do {
            data = try await Api.overview(login)
            message = ""
        } catch {
            message = error.localizedDescription
        }
    }
}

/// An employee scans this with their own phone to log in.
struct EmployeeCode: View {
    let login: Login
    let staffKey: String

    var body: some View {
        VStack(spacing: 20) {
            Text("Let your employee scan this in the app, under “Employee”.").multilineTextAlignment(.center)
            if let image = qr("https://www.growyourproof.com/app/scan.html#\(login.cardId).\(staffKey)") {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit().frame(maxWidth: 280)
            }
        }
        .padding(24)
        .navigationTitle("Employee code")
    }

    private func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let image = CIContext().createCGImage(output, from: output.extent)
        else { return nil }
        return UIImage(cgImage: image)
    }
}
