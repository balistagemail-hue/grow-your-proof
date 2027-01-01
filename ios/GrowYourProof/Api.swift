import Foundation

struct ScanResult: Decodable {
    let name: String
    let stamps: Int
    let goal: Int
    let reward: String
    var added: Int?
    var walletWarning: String?
    /// Comes with the first look only.
    var card: CardDesign?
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
        // Days and months follow the clock of this phone.
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId)
            .appending(queryItems: [URLQueryItem(name: "tz", value: TimeZone.current.identifier)]))
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return try await send(request)
    }

    static func save(_ design: CardDesign, login: Login) async throws {
        struct Body: Encodable { let design: CardDesign }
        try await patch(Body(design: design), login: login)
    }

    static func save(spend: Double, login: Login) async throws {
        try await patch(["spend": spend], login: login)
    }

    private struct Done: Decodable { let ok: Bool }
    private static func patch(_ body: some Encodable, login: Login) async throws {
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.httpBody = try JSONEncoder().encode(body)
        let _: Done = try await send(request)
    }

    static func logIn(email: String, password: String) async throws -> Login {
        try await logIn(["email": email, "password": password], owner: true)
    }

    static func logIn(code: String) async throws -> Login {
        try await logIn(["code": code], owner: false)
    }

    private static func logIn(_ body: [String: String], owner: Bool) async throws -> Login {
        struct Reply: Decodable { let cardId, key, business: String }
        let reply: Reply = try await send(appLogin(body))
        return Login(cardId: reply.cardId, staffKey: reply.key, business: reply.business, owner: owner)
    }

    static func addEmployee(name: String, email: String, login: Login) async throws -> NewEmployee {
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId).appending(path: "staff"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.httpBody = try JSONEncoder().encode(["name": name, "email": email])
        return try await send(request)
    }

    static func removeEmployee(_ id: String, login: Login) async throws {
        struct Reply: Decodable { let ok: Bool }
        let url = base.appending(path: "cards").appending(path: login.cardId).appending(path: "staff")
            .appending(queryItems: [URLQueryItem(name: "employee", value: id)])
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        let _: Reply = try await send(request)
    }

    static func setAccess(_ id: String, on: Bool, login: Login) async throws {
        struct Body: Encodable { let employee: String; let on: Bool }
        struct Reply: Decodable { let ok: Bool }
        var request = URLRequest(url: base.appending(path: "cards").appending(path: login.cardId).appending(path: "staff"))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(login.staffKey, forHTTPHeaderField: "x-admin-key")
        request.httpBody = try JSONEncoder().encode(Body(employee: id, on: on))
        let _: Reply = try await send(request)
    }

    static func newPassword(for email: String) async throws {
        struct Body: Encodable { let email: String; let reset = true }
        struct Reply: Decodable { let ok: Bool }
        var request = try appLogin([:])
        request.httpBody = try JSONEncoder().encode(Body(email: email))
        let _: Reply = try await send(request)
    }

    private static func appLogin(_ body: [String: String]) throws -> URLRequest {
        var request = URLRequest(url: base.appending(path: "app-login"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONEncoder().encode(body)
        return request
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
