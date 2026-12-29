import SwiftUI

@main
struct GrowYourProofApp: App {
    var body: some Scene {
        WindowGroup {
            RootView().tint(Color.brand)
        }
    }
}

extension Color {
    static let brand = Color(red: 0x18 / 255, green: 0x79 / 255, blue: 0x3F / 255)
}

struct RootView: View {
    @State private var login = Login.load()

    var body: some View {
        if let login {
            if login.isOwner {
                ManagerTabs(login: login, signOut: signOut)
            } else {
                ScannerScreen(login: login, signOut: signOut)
            }
        } else {
            PairScreen { new in
                new.save()
                login = new
            }
        }
    }

    private func signOut() {
        Login.remove()
        login = nil
    }
}
