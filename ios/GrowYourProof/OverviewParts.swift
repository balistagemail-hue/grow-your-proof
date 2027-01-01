import Charts
import SwiftUI

// The building blocks of the manager's overview.

extension Color {
    static let crown = Color(red: 0.97, green: 0.78, blue: 0.27)
}

/// A white rounded block on the soft green page.
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 22))
    }
}

/// The big green block: what happened today, and the past week.
struct TodayBlock: View {
    let data: Overview

    var body: some View {
        let today = data.days.last
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Today").font(.headline)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).opacity(0.7)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(today?.stamps ?? 0)").font(.system(size: 54, weight: .heavy, design: .rounded))
                Text(today?.stamps == 1 ? "stamp" : "stamps").font(.title3.bold())
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Set(data.today.map(\.name)).count) customers")
                    Text("\(today?.rewards ?? 0) rewards")
                }
                .font(.subheadline)
            }
            Chart(data.days.suffix(7), id: \.date) { day in
                BarMark(x: .value("Day", weekday(day.date)), y: .value("Stamps", day.stamps), width: 18)
                    .cornerRadius(4)
                    .foregroundStyle(day.date == today?.date ? Color.crown : .white.opacity(0.55))
            }
            .chartYAxis(.hidden)
            .chartXAxis { AxisMarks { AxisValueLabel().foregroundStyle(.white.opacity(0.85)) } }
            .frame(height: 84)
            .accessibilityLabel("Stamps in the past seven days")
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(Color.brand, in: RoundedRectangle(cornerRadius: 26))
    }

    private func weekday(_ date: String) -> String {
        Period.parse(date)?.formatted(.dateTime.weekday(.abbreviated)) ?? date
    }
}

/// One number you can tap.
struct NumberTile: View {
    let icon: String
    let value: Int
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon).font(.headline).foregroundStyle(Color.brand)
                    .frame(width: 40, height: 40).background(Color.brand.opacity(0.12), in: Circle())
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
            Text("\(value)").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(.primary)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 22))
    }
}

/// A line with an icon that opens another page.
struct MenuRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(Color.brand)
                .frame(width: 38, height: 38).background(Color.brand.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline).foregroundStyle(.primary)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

/// A customer with their place in the ranking. Number 1 gets the crown.
struct PersonRow: View {
    let place: Int
    let person: Person
    let spend: Double

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if place == 1 { Image(systemName: "crown.fill") } else { Text("\(place)").bold() }
            }
            .foregroundStyle(place == 1 ? Color.black.opacity(0.75) : Color.brand)
            .frame(width: 38, height: 38)
            .background(place == 1 ? Color.crown : Color.brand.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(person.name).font(.headline).foregroundStyle(.primary)
                Text("\(person.visits) \(person.visits == 1 ? "visit" : "visits") · \(person.stamps) stamps")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if spend > 0 {
                Text(person.spent(spend)).font(.subheadline.bold()).foregroundStyle(Color.brand)
            }
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

/// Bars per day or per month.
struct PeriodChart: View {
    let periods: [Period]
    let monthly: Bool
    let value: KeyPath<Period, Int>

    var body: some View {
        Chart(periods, id: \.date) { p in
            BarMark(x: .value("When", Period.parse(p.date) ?? .now, unit: monthly ? .month : .day), y: .value("Number", p[keyPath: value]))
                .cornerRadius(4)
                .foregroundStyle(p.date == periods.last?.date ? Color.brand : Color.brand.opacity(0.4))
        }
        .chartXAxis {
            // Chosen by hand, so the last label is never cut off at the edge.
            AxisMarks(values: (monthly ? [1, 4, 7, 10] : [2, 9, 16, 23]).filter { $0 < periods.count }.compactMap { Period.parse(periods[$0].date) }) {
                AxisValueLabel(format: monthly ? .dateTime.month(.abbreviated) : .dateTime.day().month(.abbreviated))
            }
        }
        // Without this an empty chart shows strange halves on the scale.
        .chartYScale(domain: 0...max(4, periods.map { $0[keyPath: value] }.max() ?? 0))
        .frame(height: 190)
    }
}

/// One scan: who, when and how much.
struct ScanRow: View {
    let scan: Scan
    let withDate: Bool

    var body: some View {
        let when = Date(timeIntervalSince1970: scan.at / 1000)
        HStack {
            Image(systemName: scan.stamps == 0 ? "gift.fill" : "checkmark.seal.fill").foregroundStyle(Color.brand)
            Text(scan.name)
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(scan.stamps == 0 ? "Reward" : scan.stamps == 1 ? "1 stamp" : "\(scan.stamps) stamps").bold()
                Text(withDate ? when.formatted(date: .abbreviated, time: .shortened) : when.formatted(date: .omitted, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

extension Period {
    /// "2027-01-31" or "2027-01" as a date on this phone's calendar.
    static func parse(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts.count > 2 ? parts[2] : 1))
    }
}

extension Person {
    func spent(_ perStamp: Double) -> String {
        "≈ " + (Double(stamps) * perStamp).formatted(.currency(code: "EUR").precision(.fractionLength(0)))
    }
}
