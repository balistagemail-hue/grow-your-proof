import PhotosUI
import SwiftUI

/// The manager changes the stamp card. Customers see it after saving.
struct CardScreen: View {
    let login: Login
    @State private var design: CardDesign?
    @State private var message = ""
    @State private var saving = false
    @State private var logoItem: PhotosPickerItem?
    @State private var stampItem: PhotosPickerItem?

    private let icons = ["coffee", "bakery", "hair", "snacks", "flowers", "cars", "tree"]
    private let fonts = [("standard", "Standard"), ("elegant", "Elegant"), ("round", "Round"), ("strong", "Strong"), ("hand", "Handwritten")]

    var body: some View {
        NavigationStack {
            Form {
                if let design = Binding($design) {
                    Section { preview(design.wrappedValue) }
                    Section("Text") {
                        TextField("Business name", text: design.business)
                        TextField("Reward", text: design.reward)
                        Stepper("Stamps for a reward: \(design.wrappedValue.goal)", value: design.goal, in: 5...12)
                    }
                    Section("Colours") {
                        ColorPicker("Card", selection: colour(design.bg), supportsOpacity: false)
                        ColorPicker("Text", selection: colour(design.fg), supportsOpacity: false)
                        ColorPicker("Details", selection: colour(design.accent), supportsOpacity: false)
                    }
                    Section("Stamp") {
                        Picker("Picture", selection: Binding(
                            get: { (design.wrappedValue.stamp ?? "").isEmpty ? design.wrappedValue.icon ?? "coffee" : "own" },
                            set: { value in
                                if value != "own" {
                                    design.wrappedValue.icon = value
                                    design.wrappedValue.stamp = ""
                                }
                            }
                        )) {
                            ForEach(icons, id: \.self) { Text($0.capitalized).tag($0) }
                            if !(design.wrappedValue.stamp ?? "").isEmpty { Text("My own picture").tag("own") }
                        }
                        PhotosPicker("Upload my own stamp", selection: $stampItem, matching: .images)
                    }
                    Section("Logo") {
                        PhotosPicker("Upload logo", selection: $logoItem, matching: .images)
                        if !(design.wrappedValue.logo ?? "").isEmpty {
                            Button("Remove logo", role: .destructive) { design.wrappedValue.logo = "" }
                        }
                    }
                    Section("Font") {
                        Picker("Font", selection: Binding(
                            get: { design.wrappedValue.font ?? "standard" },
                            set: { design.wrappedValue.font = $0 }
                        )) {
                            ForEach(fonts, id: \.0) { Text($0.1).tag($0.0) }
                        }
                    }
                    Section {
                        Button(saving ? "Saving…" : "Save design", action: save)
                            .font(.headline).frame(maxWidth: .infinity).disabled(saving)
                    }
                } else if message.isEmpty {
                    ProgressView()
                }
                if !message.isEmpty { Text(message) }
            }
            .navigationTitle("Stamp card")
            .task { if design == nil { await load() } }
            .onChange(of: logoItem) { _, item in pick(item, side: 400) { design?.logo = $0 } }
            .onChange(of: stampItem) { _, item in pick(item, side: 200) { design?.stamp = $0 } }
        }
    }

    private func preview(_ d: CardDesign) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let logo = image(d.logo) {
                Image(uiImage: logo).resizable().scaledToFit().frame(height: 44)
            } else {
                Text(d.business).font(.title2.bold())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 10) {
                ForEach(0..<d.goal, id: \.self) { i in
                    Circle().stroke(Color(hex: d.bg), lineWidth: 2)
                        .overlay {
                            if i < 3 {
                                if let stamp = image(d.stamp) {
                                    Image(uiImage: stamp).resizable().scaledToFit().padding(5)
                                } else {
                                    Image(systemName: "checkmark").foregroundStyle(Color(hex: d.bg))
                                }
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 14))
            Text(d.reward).font(.headline).foregroundStyle(Color(hex: d.accent))
        }
        .foregroundStyle(Color(hex: d.fg))
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: d.bg), in: RoundedRectangle(cornerRadius: 18))
    }

    private func image(_ dataURL: String?) -> UIImage? {
        guard let base64 = dataURL?.split(separator: ",").last, let data = Data(base64Encoded: String(base64)) else { return nil }
        return UIImage(data: data)
    }

    private func colour(_ hex: Binding<String>) -> Binding<Color> {
        Binding(get: { Color(hex: hex.wrappedValue) }, set: { hex.wrappedValue = $0.hex })
    }

    /// Shrinks a photo until the website accepts it (a PNG under 150,000 characters).
    private func pick(_ item: PhotosPickerItem?, side: CGFloat, use: @escaping (String) -> Void) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self), let photo = UIImage(data: data) else {
                message = "That picture could not be read."
                return
            }
            var limit = side
            while limit >= 50 {
                let scale = min(1, limit / max(photo.size.width, photo.size.height))
                let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let png = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
                    photo.draw(in: CGRect(origin: .zero, size: size))
                }
                let url = "data:image/png;base64," + png.base64EncodedString()
                if url.count < 150_000 { return use(url) }
                limit *= 0.75
            }
            message = "That picture is too large."
        }
    }

    private func load() async {
        do {
            design = try await Api.overview(login).card
            message = ""
        } catch {
            message = error.localizedDescription
        }
    }

    private func save() {
        guard let design else { return }
        saving = true
        message = ""
        Task {
            defer { saving = false }
            do {
                try await Api.save(design, login: login)
                message = "Saved ✓"
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    /// "#rrggbb", the way the website stores colours.
    var hex: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(r), byte(g), byte(b))
    }
}
