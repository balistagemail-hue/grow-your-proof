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
            ScannerScreen(login: login) {
                Login.remove()
                self.login = nil
            }
        } else {
            PairScreen { new in
                new.save()
                login = new
            }
        }
    }
}
