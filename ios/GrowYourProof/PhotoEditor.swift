import SwiftUI

/// A picture waiting to be cropped.
struct PhotoToEdit: Identifiable {
    enum Use { case logo, stamp }
    let id = UUID()
    let image: UIImage
    let use: Use
}

/// Works like making a sticker in WhatsApp: the subject is found by itself, the rest fades away.
/// The manager can also keep the whole photo and crop it.
struct PhotoEditor: View {
    enum Shape: String, CaseIterable, Identifiable {
        case whole = "Whole", square = "Square", wide = "Wide", circle = "Circle"
        var id: String { rawValue }
    }
    /// What the automatic cutting gives back.
    private struct Cut {
        /// In the same place as in the photo, to light it up there first.
        let inPlace: UIImage
        let plain: UIImage
        let sticker: UIImage
        let oneColour: Bool
    }

    let photo: PhotoToEdit
    var done: (_ picture: String, _ seeThrough: Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cut: Cut?
    @State private var cutting = true
    /// The photo is still there, dimmed, with the subject lit up.
    @State private var fading = false
    @State private var useCut = false
    @State private var edge: Bool
    @State private var inside: Bool
    @State private var shape: Shape
    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var message = ""
    @State private var frameSize = CGSize(width: 1, height: 1)
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: CGFloat = 1

    init(photo: PhotoToEdit, done: @escaping (String, Bool) -> Void) {
        self.photo = photo
        self.done = done
        _shape = State(initialValue: photo.use == .stamp ? .circle : .whole)
        _edge = State(initialValue: photo.use == .stamp)
        // In a logo the holes in the letters go too. In a stamp, white inside the picture belongs to it.
        _inside = State(initialValue: photo.use == .logo)
    }

    private var shapes: [Shape] { photo.use == .stamp ? [.circle, .square] : [.whole, .wide, .square] }
    private var showsCut: Bool { useCut && !fading && cut != nil }
    private var image: UIImage {
        guard showsCut, let cut else { return photo.image }
        return edge ? cut.sticker : cut.plain
    }
    private var aspect: CGFloat {
        if fading || cutting { return ratio(photo.image) }
        if showsCut { return photo.use == .stamp ? 1 : ratio(image) }
        switch shape {
        case .whole: return ratio(photo.image)
        case .wide: return 3
        case .square, .circle: return 1
        }
    }
    private func ratio(_ image: UIImage) -> CGFloat { min(max(image.size.width / max(image.size.height, 1), 0.5), 5) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    crop
                    if cutting || fading {
                        Label("Cutting out your picture…", systemImage: "scissors").font(.headline).foregroundStyle(Color.brand)
                    } else {
                        choices
                    }
                    if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                }
                .padding(20)
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: use) {
                    Text("Put it on my card").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(cutting || fading)
                .padding(20)
            }
            .navigationTitle(photo.use == .stamp ? "Your stamp" : "Your logo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task { await cutOut(first: true) }
            .onChange(of: shape) { _, _ in recentre() }
            .onChange(of: useCut) { _, _ in recentre() }
            .onChange(of: inside) { _, _ in Task { await cutOut(first: false) } }
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder private var choices: some View {
        if let cut {
            Picker("Picture", selection: $useCut.animation(.snappy)) {
                Text("Cut out").tag(true)
                Text("Whole photo").tag(false)
            }
            .pickerStyle(.segmented)
            if useCut {
                Toggle("White edge, like a sticker", isOn: $edge)
                if cut.oneColour { Toggle("Also cut inside letters and shapes", isOn: $inside) }
            }
        }
        if !useCut {
            Picker("Shape", selection: $shape) { ForEach(shapes) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
        }
        Slider(value: $zoom, in: 0.5...5) { Text("Zoom") } minimumValueLabel: { Image(systemName: "minus.magnifyingglass") } maximumValueLabel: { Image(systemName: "plus.magnifyingglass") }
        Text("Drag to move it, pinch to zoom.").font(.footnote).foregroundStyle(.secondary)
    }

    private var crop: some View {
        let round = shape == .circle && !showsCut && !fading && !cutting
        return Checkerboard()
            .aspectRatio(aspect, contentMode: .fit)
            .overlay {
                ZStack {
                    Image(uiImage: image).resizable().scaledToFit()
                        .blur(radius: fading ? 6 : 0)
                        .overlay(Color.black.opacity(fading ? 0.55 : 0))
                    if fading, let cut {
                        // A light line around the subject, as in WhatsApp.
                        Image(uiImage: cut.inPlace).resizable().scaledToFit()
                            .shadow(color: .white, radius: 2).shadow(color: .white, radius: 2)
                            .transition(.opacity)
                    }
                }
                .scaleEffect(zoom * pinch)
                .offset(x: offset.width + drag.width, y: offset.height + drag.height)
            }
            .background(GeometryReader { space in
                Color.clear.onAppear { frameSize = space.size }.onChange(of: space.size) { _, now in frameSize = now }
            })
            .clipShape(RoundedRectangle(cornerRadius: round ? 1000 : 14))
            .overlay(RoundedRectangle(cornerRadius: round ? 1000 : 14).stroke(Color.brand.opacity(0.5), lineWidth: 2))
            .frame(maxHeight: 340)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onEnded { value in
                        // The middle of the picture stays inside the frame, so it never gets lost.
                        offset.width = min(max(offset.width + value.translation.width, -frameSize.width * zoom / 2), frameSize.width * zoom / 2)
                        offset.height = min(max(offset.height + value.translation.height, -frameSize.height * zoom / 2), frameSize.height * zoom / 2)
                    }
                    .simultaneously(with: MagnifyGesture()
                        .updating($pinch) { value, state, _ in state = value.magnification }
                        .onEnded { zoom = min(max(zoom * $0.magnification, 0.5), 5) }),
                isEnabled: !cutting && !fading
            )
            .accessibilityLabel("Your picture")
    }

    private func recentre() {
        zoom = 1
        offset = .zero
    }

    private func cutOut(first: Bool) async {
        guard let source = photo.image.cgImage else { return cutting = false }
        let inside = inside
        let found = await Task.detached(priority: .userInitiated) { () -> Cut? in
            guard let result = Cutout.run(source, inside: inside), let small = Cutout.trim(result.image),
                  let sticker = Cutout.sticker(small) else { return nil }
            return Cut(inPlace: UIImage(cgImage: result.image), plain: UIImage(cgImage: small), sticker: UIImage(cgImage: sticker), oneColour: result.plain)
        }.value
        guard first else {
            if let found { cut = found }
            return
        }
        guard let found else {
            cutting = false
            message = "We could not find the subject in this photo, so you see the whole photo. A clear subject on a calm background works best."
            return
        }
        cut = found
        withAnimation(.easeInOut(duration: 0.4)) {
            cutting = false
            fading = true
        }
        if !reduceMotion { try? await Task.sleep(for: .seconds(1.1)) }
        withAnimation(.snappy(duration: 0.5)) {
            fading = false
            useCut = true
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func use() {
        // Same placing as on the screen, drawn larger.
        let image = image
        let width: CGFloat = photo.use == .stamp ? 240 : 480
        let size = CGSize(width: width, height: (width / aspect).rounded())
        let scale = size.width / frameSize.width
        let fit = min(size.width / image.size.width, size.height / image.size.height) * zoom
        let drawn = CGSize(width: image.size.width * fit, height: image.size.height * fit)
        let place = CGRect(x: (size.width - drawn.width) / 2 + offset.width * scale,
                           y: (size.height - drawn.height) / 2 + offset.height * scale, width: drawn.width, height: drawn.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let result = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            if shape == .circle && !showsCut { UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).addClip() }
            image.draw(in: place)
        }
        guard let url = result.dataURL() else {
            message = "That picture is too large."
            return
        }
        done(url, showsCut)
        dismiss()
    }
}

/// Shows where a picture is see-through.
private struct Checkerboard: View {
    var body: some View {
        Canvas { context, size in
            let side: CGFloat = 12
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            for row in 0...Int(size.height / side) {
                for column in 0...Int(size.width / side) where (row + column).isMultiple(of: 2) {
                    context.fill(Path(CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side, width: side, height: side)), with: .color(.gray.opacity(0.22)))
                }
            }
        }
    }
}

extension UIImage {
    /// Upright, and no larger than needed for cropping.
    func prepared(side: CGFloat = 1000) -> UIImage {
        let scale = min(1, side / max(size.width, size.height))
        return drawn(CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale)))
    }

    /// A PNG the website accepts: under 150,000 characters. Smaller until it fits.
    func dataURL() -> String? {
        var scale: CGFloat = 1
        while size.width * scale >= 50 {
            let small = drawn(CGSize(width: size.width * scale, height: size.height * scale))
            if let png = small.pngData(), png.count < 110_000 { return "data:image/png;base64," + png.base64EncodedString() }
            scale *= 0.8
        }
        return nil
    }

    private func drawn(_ size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(in: CGRect(origin: .zero, size: size)) }
    }
}
