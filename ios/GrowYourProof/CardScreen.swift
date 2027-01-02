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
    @State private var editing: PhotoToEdit?

    private let icons = ["coffee", "bakery", "hair", "snacks", "flowers", "cars", "tree", "plain"]
    private let fonts = [("standard", "Standard"), ("elegant", "Elegant"), ("round", "Round"), ("strong", "Strong"), ("hand", "Handwritten")]

    var body: some View {
        NavigationStack {
            Form {
                if let design = Binding($design) {
                    Section { CardPreview(design: design.wrappedValue) } footer: { Text("This is what your customer sees. The code is an example.").padding(.horizontal) }
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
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
                            ForEach(icons, id: \.self) { Text($0 == "plain" ? "Coloured circle" : $0.capitalized).tag($0) }
                            if !(design.wrappedValue.stamp ?? "").isEmpty { Text("My own picture").tag("own") }
                        }
                        if design.wrappedValue.icon == "plain", (design.wrappedValue.stamp ?? "").isEmpty {
                            ColorPicker("Colour of the circle", selection: colour(Binding(
                                get: { design.wrappedValue.dot ?? design.wrappedValue.bg },
                                set: { design.wrappedValue.dot = $0 }
                            )), supportsOpacity: false)
                        }
                        if !(design.wrappedValue.stamp ?? "").isEmpty {
                            Button("Cut out or crop") { edit(design.wrappedValue.stamp, .stamp) }
                        }
                        PhotosPicker("Upload my own stamp", selection: $stampItem, matching: .images)
                    }
                    Section("Logo") {
                        PhotosPicker("Upload logo", selection: $logoItem, matching: .images)
                        if !(design.wrappedValue.logo ?? "").isEmpty {
                            Button("Cut out or crop") { edit(design.wrappedValue.logo, .logo) }
                            Toggle("White block behind the logo", isOn: Binding(
                                get: { design.wrappedValue.logoBg != "none" },
                                set: { design.wrappedValue.logoBg = $0 ? "" : "none" }
                            ))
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
                }
                if !message.isEmpty { Text(message) }
            }
            .overlay {
                if design == nil && message.isEmpty { TreeLoader(text: "Getting your card…").background(Color(uiColor: .systemGroupedBackground)) }
            }
            .navigationTitle("Stamp card")
            .task { if design == nil { await load() } }
            .onChange(of: logoItem) { _, item in pick(item, for: .logo) }
            .onChange(of: stampItem) { _, item in pick(item, for: .stamp) }
            .sheet(item: $editing) { photo in
                PhotoEditor(photo: photo) { picture, seeThrough in
                    if photo.use == .stamp {
                        design?.stamp = picture
                    } else {
                        design?.logo = picture
                        if seeThrough { design?.logoBg = "none" }
                    }
                }
            }
        }
    }

    private func colour(_ hex: Binding<String>) -> Binding<Color> {
        Binding(get: { Color(hex: hex.wrappedValue) }, set: { hex.wrappedValue = $0.hex })
    }

    /// The chosen photo goes to the editor first, to crop it or take the background out.
    private func pick(_ item: PhotosPickerItem?, for use: PhotoToEdit.Use) {
        guard let item else { return }
        logoItem = nil
        stampItem = nil
        Task {
            if let data = try? await item.loadTransferable(type: Data.self), let photo = UIImage(data: data) {
                editing = PhotoToEdit(image: photo.prepared(), use: use)
            } else {
                message = "That picture could not be read."
            }
        }
    }

    private func edit(_ picture: String?, _ use: PhotoToEdit.Use) {
        if let image = StampCard.picture(picture) { editing = PhotoToEdit(image: image.prepared(), use: use) }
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
