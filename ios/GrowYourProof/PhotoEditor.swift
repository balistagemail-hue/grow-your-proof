import SwiftUI

/// A picture waiting to be cropped.
struct PhotoToEdit: Identifiable {
    enum Use { case logo, stamp }
    let id = UUID()
    let image: UIImage
    let use: Use
}

/// Crop a logo or stamp, and take the background out if you like.
struct PhotoEditor: View {
    enum Shape: String, CaseIterable, Identifiable {
        case whole = "Whole", square = "Square", wide = "Wide", circle = "Circle"
        var id: String { rawValue }
    }

    let photo: PhotoToEdit
    var done: (_ picture: String, _ seeThrough: Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var shape: Shape
    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var remove = false
    @State private var inside = false
    @State private var plain = false
    @State private var cut: UIImage?
    @State private var busy = false
    @State private var message = ""
    @State private var frameSize = CGSize(width: 1, height: 1)
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: CGFloat = 1

    init(photo: PhotoToEdit, done: @escaping (String, Bool) -> Void) {
        self.photo = photo
        self.done = done
        _shape = State(initialValue: photo.use == .stamp ? .square : .whole)
    }

    private var shapes: [Shape] { photo.use == .stamp ? [.square, .circle] : [.whole, .wide, .square] }
    private var image: UIImage { remove ? cut ?? photo.image : photo.image }
    private var aspect: CGFloat {
        switch shape {
        case .whole: min(max(photo.image.size.width / max(photo.image.size.height, 1), 0.5), 5)
        case .wide: 3
        case .square, .circle: 1
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    crop
                    Text("Drag the picture to move it. Pinch or use the slider to zoom.").font(.footnote).foregroundStyle(.secondary)
                    Slider(value: $zoom, in: 0.5...5) { Text("Zoom") } minimumValueLabel: { Image(systemName: "minus.magnifyingglass") } maximumValueLabel: { Image(systemName: "plus.magnifyingglass") }
                    Picker("Shape", selection: $shape) { ForEach(shapes) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    Toggle("Remove the background", isOn: $remove).font(.headline)
                    if remove && plain { Toggle("Also inside letters and shapes", isOn: $inside) }
                    if busy { ProgressView("Removing the background…") }
                    if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(.red) }
                }
                .padding(20)
            }
            .navigationTitle(photo.use == .stamp ? "Your stamp" : "Your logo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Use", action: use).bold().disabled(busy) }
            }
            .onChange(of: shape) { _, _ in
                zoom = 1
                offset = .zero
            }
            .onChange(of: remove) { _, on in if on { removeBackground() } }
            .onChange(of: inside) { _, _ in removeBackground() }
        }
        .interactiveDismissDisabled()
    }

    private var crop: some View {
        Checkerboard()
            .aspectRatio(aspect, contentMode: .fit)
            .overlay {
                Image(uiImage: image).resizable().scaledToFit()
                    .scaleEffect(zoom * pinch)
                    .offset(x: offset.width + drag.width, y: offset.height + drag.height)
            }
            .background(GeometryReader { space in
                Color.clear.onAppear { frameSize = space.size }.onChange(of: space.size) { _, now in frameSize = now }
            })
            .clipShape(RoundedRectangle(cornerRadius: shape == .circle ? 1000 : 6))
            .overlay(RoundedRectangle(cornerRadius: shape == .circle ? 1000 : 6).stroke(Color.brand, lineWidth: 2))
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
                        .onEnded { zoom = min(max(zoom * $0.magnification, 0.5), 5) })
            )
            .accessibilityLabel("Picture to crop")
    }

    private func removeBackground() {
        guard let source = photo.image.cgImage else { return }
        busy = true
        message = ""
        let inside = inside
        Task {
            let result = await Task.detached(priority: .userInitiated) { Cutout.run(source, inside: inside) }.value
            busy = false
            if let result {
                cut = UIImage(cgImage: result.image)
                plain = result.plain
            } else {
                remove = false
                message = "We could not find the background in this picture. Try one with a plain background."
            }
        }
    }

    private func use() {
        // Same placing as on the screen, drawn larger.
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
            if shape == .circle { UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).addClip() }
            image.draw(in: place)
        }
        guard let url = result.dataURL() else {
            message = "That picture is too large."
            return
        }
        done(url, remove)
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
