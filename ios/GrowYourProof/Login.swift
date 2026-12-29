import Foundation
import Security

/// Which business this phone stamps for. The key can only scan and stamp.
struct Login: Codable, Equatable {
    let cardId: String
    let staffKey: String
    var business: String
    /// The manager's key also opens the overview and the card design.
    var owner: Bool?
    var isOwner: Bool { owner == true }

    init(cardId: String, staffKey: String, business: String, owner: Bool) {
        self.cardId = cardId
        self.staffKey = staffKey
        self.business = business
        self.owner = owner
    }

    /// Reads the employee code (…/app/scan.html#<card>.<key>) or the manager's
    /// private link (…/app/dashboard.html#<card>.<key>).
    init?(code: String) {
        guard let url = URL(string: code.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https",
              ["growyourproof.com", "www.growyourproof.com"].contains(url.host() ?? ""),
              ["/app/scan.html", "/app/dashboard.html"].contains(url.path),
              let parts = url.fragment?.split(separator: "."), parts.count >= 2
        else { return nil }
        cardId = String(parts[0])
        staffKey = String(parts[1])
        business = ""
        owner = url.path == "/app/dashboard.html"
    }

    // The key is kept in the iPhone's Keychain.
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.growyourproof.scanner",
        kSecAttrAccount as String: "login",
    ]

    static func load() -> Login? {
        var request = query
        request[kSecReturnData as String] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(Login.self, from: data)
    }

    func save() {
        Login.remove()
        var item = Login.query
        item[kSecValueData as String] = try? JSONEncoder().encode(self)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static func remove() {
        SecItemDelete(query as CFDictionary)
    }
}
