import Foundation

struct ScanResult: Decodable {
    let name: String
    let stamps: Int
    let goal: Int
    let reward: String
    var added: Int?
    var walletWarning: String?
}

struct ApiError: LocalizedError {
    let errorDescription: String?
}

enum Api {
    private static let base = URL(string: "https://www.growyourproof.com/api/")!

    static func scan(_ token: String, action: String, count: Int = 1, login: Login) async throws -> ScanResult {
        var request = URLRequest(url: base.appending(path: "scan"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["token": token, "action": action, "count": count])
        return try await send(request)
    }

    static func overview(_ login: Login) async throws -> Overview {
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId))
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return try await send(request)
    }

    static func save(_ design: CardDesign, login: Login) async throws {
        struct Body: Encodable { let design: CardDesign }
        struct Reply: Decodable { let ok: Bool }
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.httpBody = try JSONEncoder().encode(Body(design: design))
        let _: Reply = try await send(request)
    }

    /// Mails the manager their private link.
    static func mailLink(to email: String) async throws {
        struct Reply: Decodable { let ok: Bool }
        var request = URLRequest(url: base.appending(path: "login"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONEncoder().encode(["email": email])
        let _: Reply = try await send(request)
    }

    static func business(cardId: String) async throws -> String {
        struct Reply: Decodable {
            struct Card: Decodable { let business: String }
            let card: Card
        }
        let reply: Reply = try await send(URLRequest(url: base.appending(path: "cards").appending(path: cardId)))
        return reply.card.business
    }

    private static func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            // A paused card gets our own words: the app never talks about buying.
            if status == 402 { throw ApiError(errorDescription: "This card is paused. Ask the business owner.") }
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw ApiError(errorDescription: message ?? "Something went wrong")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
