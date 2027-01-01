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
    /// Colour of a full stamp when the picture is "plain".
    var dot: String?
    /// "none": no white block behind the logo.
    var logoBg: String?
}

struct Person: Decodable, Hashable {
    let name: String
    /// All stamps ever, and the ones on the card right now.
    let stamps, onCard: Int
    let visits, rewards: Int
    let lastVisit, since: Double
}

/// One scan: stamps, or the reward when stamps is 0.
struct Scan: Decodable, Hashable {
    let name: String
    let at: Double
    let stamps: Int
}

/// The total of one day ("2027-01-31") or month ("2027-01").
struct Period: Decodable, Hashable {
    let date: String
    let stamps, rewards: Int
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
    /// Who comes most first.
    let people: [Person]
    let days, months: [Period]
    let today, gifts: [Scan]
    /// Some stamps are from before we kept the date.
    let undated: Bool
    let inAppleWallet: Int
    let hasLocation: Bool
    /// Average euros per stamp, 0 when not filled in.
    let spend: Double
    let paused: Bool
    let stats: Stats
}
