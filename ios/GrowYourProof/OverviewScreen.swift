import SwiftUI

extension Color {
    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
}

private enum Page: Hashable { case customers, returning, stamps, rewards, quiet, nearby, employees }

/// The manager's first screen. Everything on it can be tapped.
struct OverviewScreen: View {
    let login: Login
    var signOut: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var data: Overview?
    @State private var message = ""
    @State private var confirmSignOut = false
    private var loading: Bool { data == nil && message.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !message.isEmpty {
                        Panel {
                            Text(message)
                            Button("Try again") {
                                message = ""
                                Task { await load() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    if let data { blocks(data) }
                }
                .padding(16)
            }
            .opacity(loading ? 0 : 1)
            .overlay { if loading { TreeLoader().transition(.opacity) } }
            .greenPage()
            .animation(.easeOut(duration: 0.35), value: loading)
            .navigationTitle(login.business)
            .toolbar(loading ? .hidden : .visible, for: .navigationBar)
            .toolbar { Button("Sign out") { confirmSignOut = true } }
            .confirmationDialog("Sign out of \(login.business)?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive, action: signOut)
            }
            .navigationDestination(for: Page.self) { page in
                if let data { destination(page, data) }
            }
            .navigationDestination(for: Person.self) { person in
                if let data { CustomerScreen(person: person, design: data.card, spend: data.spend) }
            }
            .refreshable { await load() }
            .task { await load() }
            .onChange(of: phase) { _, now in if now == .active { Task { await load() } } }
        }
    }

    @ViewBuilder private func blocks(_ data: Overview) -> some View {
        if data.paused {
            Panel { Label("This card is paused.", systemImage: "pause.circle.fill").font(.headline).foregroundStyle(.red) }
        }
        NavigationLink(value: Page.stamps) { TodayBlock(data: data) }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
            NavigationLink(value: Page.customers) { NumberTile(icon: "person.2.fill", value: data.stats.customers, title: "Customers") }
            NavigationLink(value: Page.returning) { NumberTile(icon: "arrow.uturn.left", value: data.stats.returning, title: "Came back") }
            NavigationLink(value: Page.stamps) { NumberTile(icon: "checkmark.seal.fill", value: data.stats.stamps, title: "Stamps given") }
            NavigationLink(value: Page.rewards) { NumberTile(icon: "gift.fill", value: data.stats.rewards, title: "Rewards given") }
        }
        Panel {
            NavigationLink(value: Page.nearby) {
                MenuRow(icon: "location.fill", title: "Nearby notifications", detail: data.hasLocation ? "On" : "Off")
            }
            Divider()
            NavigationLink(value: Page.quiet) {
                MenuRow(icon: "moon.zzz.fill", title: "Not seen for a month", detail: count(data.quietPeople.count, "customer"))
            }
            Divider()
            NavigationLink(value: Page.employees) {
                MenuRow(icon: "person.badge.key.fill", title: "Employees",
                        detail: "\(data.staff.filter(\.on).count) of \(data.staff.count) with access")
            }
        }
    }

    @ViewBuilder private func destination(_ page: Page, _ data: Overview) -> some View {
        switch page {
        case .customers:
            PeopleScreen(title: "Customers", intro: "Number 1 comes most often.", people: data.people, login: login, spend: data.spend, saved: load)
        case .returning:
            PeopleScreen(title: "Came back", intro: "Customers who visited on 2 days or more. Number 1 came back most.",
                         people: data.people.filter { $0.visits >= 2 }, login: login, spend: data.spend, saved: load)
        case .quiet:
            PeopleScreen(title: "Not seen for a month", intro: "They have not been in for 30 days.", people: data.quietPeople,
                         login: login, spend: data.spend, saved: load)
        case .stamps:
            TotalsScreen(title: "Stamps given", total: data.stats.stamps, value: \.stamps, data: data, scans: data.today, listTitle: "Today")
        case .rewards:
            TotalsScreen(title: "Rewards given", total: data.stats.rewards, value: \.rewards, data: data, scans: data.gifts, listTitle: "Who got a reward")
        case .nearby:
            NearbyScreen(data: data)
        case .employees:
            TeamScreen(login: login)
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

/// A ranking of customers, with what they spent when the manager filled in an average.
struct PeopleScreen: View {
    let title: String
    let intro: String
    let people: [Person]
    let login: Login
    let spend: Double
    var saved: () async -> Void
    @State private var amount = ""
    @State private var message = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Panel {
                    Text(intro).font(.subheadline).foregroundStyle(.secondary)
                    if people.isEmpty { Text("Nobody yet.").font(.headline) }
                    ForEach(Array(people.enumerated()), id: \.offset) { i, person in
                        if i > 0 { Divider() }
                        NavigationLink(value: person) { PersonRow(place: i + 1, person: person, spend: spend) }
                    }
                }
                Panel {
                    Text("What do they spend?").font(.headline)
                    Text("Fill in the average amount for one stamp. We multiply it by the stamps, so it is an estimate, not your till.")
                        .font(.footnote).foregroundStyle(.secondary)
                    HStack {
                        Text("€")
                        TextField("5", text: $amount).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
                        Button("Save", action: save).buttonStyle(.borderedProminent)
                    }
                    if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .padding(16)
        }
        .greenPage()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(title)
        .onAppear { if spend > 0 { amount = spend.formatted(.number.grouping(.never)) } }
    }

    private func save() {
        guard let value = Double(amount.replacingOccurrences(of: ",", with: ".")), (0...10000).contains(value) else {
            message = "Type an amount, for example 5."
            return
        }
        Task {
            do {
                try await Api.save(spend: value, login: login)
                await saved()
                message = "Saved ✓"
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

struct CustomerScreen: View {
    let person: Person
    let design: CardDesign
    let spend: Double

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                StampCard(design: design, stamps: person.onCard, customer: person.name)
                Panel {
                    line("Visits", "\(person.visits)")
                    line("Stamps in total", "\(person.stamps)")
                    line("Rewards", "\(person.rewards)")
                    if spend > 0 { line("Spent, estimated", person.spent(spend)) }
                    line("Last visit", person.lastVisit > 0 ? date(person.lastVisit) : "Not yet")
                    line("Customer since", date(person.since))
                }
            }
            .padding(16)
        }
        .greenPage()
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func line(_ label: String, _ value: String) -> some View {
        LabeledContent(label) { Text(value).bold().foregroundStyle(.primary) }
    }

    private func date(_ ms: Double) -> String {
        Date(timeIntervalSince1970: ms / 1000).formatted(date: .abbreviated, time: .omitted)
    }
}

/// Stamps or rewards per day and per month.
struct TotalsScreen: View {
    let title: String
    let total: Int
    let value: KeyPath<Period, Int>
    let data: Overview
    let scans: [Scan]
    let listTitle: String
    @State private var monthly = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    number("Today", data.days.last?[keyPath: value] ?? 0)
                    number("This month", data.months.last?[keyPath: value] ?? 0)
                    number("Total", total)
                }
                Panel {
                    Picker("Show", selection: $monthly) {
                        Text("Per day").tag(false)
                        Text("Per month").tag(true)
                    }
                    .pickerStyle(.segmented)
                    PeriodChart(periods: monthly ? data.months : data.days, monthly: monthly, value: value)
                    if data.undated {
                        Text("Days and months are counted from 1 January 2027. Older stamps and rewards are only in the total.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Panel {
                    Text(listTitle).font(.headline)
                    if scans.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
                    ForEach(Array(scans.enumerated()), id: \.offset) { i, scan in
                        if i > 0 { Divider() }
                        ScanRow(scan: scan, withDate: scan.stamps == 0)
                    }
                }
            }
            .padding(16)
        }
        .greenPage()
        .navigationTitle(title)
    }

    private func number(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(Color.brand)
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct NearbyScreen: View {
    let data: Overview

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Panel {
                    Label(data.hasLocation ? "Notifications are on" : "Notifications are off",
                          systemImage: data.hasLocation ? "checkmark.circle.fill" : "xmark.circle")
                        .font(.title3.bold()).foregroundStyle(data.hasLocation ? Color.brand : .secondary)
                    Text(data.hasLocation
                         ? "Customers with your card in Apple or Google Wallet can get a notification when they are near your shop."
                         : "Turn them on in your dashboard on the website: stand in your shop and tap “I’m in my shop: turn on”.")
                        .foregroundStyle(.secondary)
                }
                Panel {
                    Text("\(data.inAppleWallet)").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(Color.brand)
                    Text("customers have your card in Apple Wallet").font(.headline)
                    Text("The customer’s own phone shows the notification. Apple and Google do not tell us when that happens, so we cannot count them.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .greenPage()
        .navigationTitle("Nearby")
    }
}

extension Overview {
    var quietPeople: [Person] {
        let monthAgo = (Date.now.timeIntervalSince1970 - 30 * 86400) * 1000
        return people.filter { $0.lastVisit > 0 && $0.lastVisit < monthAgo }
    }
}

private func count(_ n: Int, _ what: String) -> String { "\(n) \(what)\(n == 1 ? "" : "s")" }

private extension View {
    func greenPage() -> some View {
        // The full width first: a page with little on it would otherwise only colour a strip.
        buttonStyle(.plain).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(uiColor: .systemGroupedBackground).overlay(Color.brand.opacity(0.07)).ignoresSafeArea())
    }
}
