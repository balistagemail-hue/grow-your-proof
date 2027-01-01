import SwiftUI

/// The customer's stamp card, in the colours of the business and laid out like the one in their wallet.
struct StampCard: View {
    let design: CardDesign
    let stamps: Int
    var customer: String?

    private static let pictures = ["coffee": "stamp-cup", "bakery": "stamp-croissant", "hair": "stamp-scissors", "snacks": "stamp-fries",
                                   "flowers": "stamp-flower", "cars": "stamp-car", "tree": "Tree"]
    private var accent: Color { Color(hex: design.accent) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let logo = Self.picture(design.logo) {
                let bare = design.logoBg == "none"
                Image(uiImage: logo).resizable().scaledToFit().frame(maxWidth: 154, maxHeight: bare ? 42 : 34, alignment: .leading)
                    .padding(.horizontal, bare ? 0 : 8).padding(.vertical, bare ? 0 : 4)
                    .background(bare ? .clear : .white, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityLabel(design.business)
            } else {
                Text(design.business).font(.title2.bold())
            }
            // Always two even rows, like the card on the website.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: (design.goal + 1) / 2), spacing: 10) {
                ForEach(0..<design.goal, id: \.self) { stamp($0) }
            }
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
            HStack {
                Text(stamps < design.goal ? "Remaining: \(design.goal - stamps)" : "🎉 Reward is ready!")
                Spacer()
                Text("Stamps: \(stamps)/\(design.goal)")
            }
            .font(.subheadline.bold())
            HStack(alignment: .top) {
                field("Reward", design.reward)
                if let customer {
                    Spacer()
                    field("Cardholder", customer)
                }
            }
        }
        .foregroundStyle(Color(hex: design.fg))
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: design.bg), in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
    }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased()).font(.caption2.bold()).kerning(1).foregroundStyle(accent)
            Text(value).font(.headline)
        }
    }

    @ViewBuilder private func stamp(_ i: Int) -> some View {
        Group {
            if i < stamps {
                if let own = Self.picture(design.stamp) {
                    Image(uiImage: own).resizable().scaledToFit()
                } else if design.icon == "plain" {
                    Circle().fill(Color(hex: design.dot ?? design.bg)).padding(1)
                } else {
                    Image(Self.pictures[design.icon ?? ""] ?? "stamp-cup").resizable().scaledToFit()
                }
            } else if i == design.goal - 1 {
                Image("stamp-gift").resizable().scaledToFit().padding(4).opacity(0.5)
            } else {
                Circle().strokeBorder(.gray.opacity(0.5), lineWidth: 1.5)
                    .overlay { Text("\(i + 1)").font(.footnote.bold()).foregroundStyle(.gray) }
            }
        }
        .frame(maxWidth: .infinity).frame(height: 46)
        .accessibilityHidden(true)
    }

    static func picture(_ dataURL: String?) -> UIImage? {
        guard let base64 = dataURL?.split(separator: ",").last, let data = Data(base64Encoded: String(base64)) else { return nil }
        return UIImage(data: data)
    }
}
