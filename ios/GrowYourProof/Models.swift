import Foundation

/// The parts of the card a manager can change. Sent back whole when saving.
struct CardDesign: Codable, Equatable {
    var business: String
    var reward: String
    var goal: Int
    var bg: String
    var fg: String
    var accent: String
    var logo: String?
    var icon: String?
    var stamp: String?
    var font: String?
    var posterBg: String?
    var posterFg: String?
}

struct Person: Decodable {
    let name: String
    let stamps: Int
}

struct Employee: Decodable, Identifiable {
    let id: String
    let name: String
    /// The manager can switch the access off and on again.
    var on: Bool
}

struct NewEmployee: Decodable {
    let code: String
    let mailed: Bool
}

struct Overview: Decodable {
    struct Stats: Decodable {
        let customers, returning, stamps, rewards: Int
    }
    let card: CardDesign
    let staff: [Employee]
    let regulars: [Person]
    let quiet: [Person]
    let paused: Bool
    let stats: Stats
}
