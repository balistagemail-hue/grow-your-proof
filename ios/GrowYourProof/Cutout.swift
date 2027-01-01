import CoreGraphics
import CoreImage
import Vision

/// Takes the background out of a picture. A plain background (most logos) goes by colour, a photo by what stands out in it.
enum Cutout {
    struct Result {
        let image: CGImage
        /// True when the background was one colour, so "inside letters" makes sense.
        let plain: Bool
    }

    static func run(_ image: CGImage, inside: Bool) -> Result? {
        if let flat = removePlain(image, inside: inside) { return Result(image: flat, plain: true) }
        return lift(image).map { Result(image: $0, plain: false) }
    }

    /// Cuts the empty space around the subject away, so it fills the stamp. Nil when nothing is left.
    static func trim(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let context = canvas(w, h) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data else { return nil }
        let p = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var left = w, right = -1, top = h, bottom = -1
        for y in 0..<h {
            for x in 0..<w where p[(y * w + x) * 4 + 3] > 24 {
                left = min(left, x); right = max(right, x); top = min(top, y); bottom = max(bottom, y)
            }
        }
        guard right - left > 8, bottom - top > 8 else { return nil }
        return image.cropping(to: CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1))
    }

    /// The white edge of a sticker, all around the subject.
    static func sticker(_ image: CGImage) -> CGImage? {
        let radius = max(3, CGFloat(max(image.width, image.height)) * 0.035), space = radius.rounded(.up) + 1
        let w = image.width, h = image.height
        guard let shape = canvas(w, h), let context = canvas(w + Int(space) * 2, h + Int(space) * 2) else { return nil }
        let whole = CGRect(x: 0, y: 0, width: w, height: h)
        shape.draw(image, in: whole)
        shape.setBlendMode(.sourceIn)
        shape.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        shape.fill(whole)
        guard let white = shape.makeImage() else { return nil }
        let place = whole.offsetBy(dx: space, dy: space)
        for step in 0..<96 {
            let angle = CGFloat(step) / 96 * 2 * .pi
            context.draw(white, in: place.offsetBy(dx: cos(angle) * radius, dy: sin(angle) * radius))
            context.draw(white, in: place.offsetBy(dx: cos(angle) * radius / 2, dy: sin(angle) * radius / 2))
        }
        context.draw(image, in: place)
        return context.makeImage()
    }

    private static func canvas(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Returns nil when the border of the picture is not one colour.
    private static func removePlain(_ image: CGImage, inside: Bool) -> CGImage? {
        let w = image.width, h = image.height
        guard w > 2, h > 2, let context = canvas(w, h) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data else { return nil }
        let p = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var border: [Int] = []
        for x in 0..<w { border += [x, (h - 1) * w + x] }
        for y in 0..<h { border += [y * w, y * w + w - 1] }
        // The middle value of the border is its colour, also when the picture touches an edge.
        func middle(_ c: Int) -> Double { Double(border.map { p[$0 * 4 + c] }.sorted()[border.count / 2]) }
        let bg = [middle(0), middle(1), middle(2)]
        if middle(3) < 128 { return image } // already see-through
        func distance(_ i: Int) -> Double {
            max(abs(Double(p[i * 4]) - bg[0]), abs(Double(p[i * 4 + 1]) - bg[1]), abs(Double(p[i * 4 + 2]) - bg[2]))
        }
        let near = 14.0, far = 70.0
        guard Double(border.filter { distance($0) < 24 }.count) > Double(border.count) * 0.8 else { return nil }

        var gone = [Bool](repeating: inside, count: w * h)
        if !inside {
            var stack = border.filter { distance($0) < far }
            for i in stack { gone[i] = true }
            while let i = stack.popLast() {
                // Walk on over the background only, so a soft edge is as far as it goes.
                guard distance(i) < near * 2 else { continue }
                let x = i % w
                for next in [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]
                where next >= 0 && next < w * h && !gone[next] && distance(next) < far {
                    gone[next] = true
                    stack.append(next)
                }
            }
        }
        for i in 0..<(w * h) where gone[i] {
            let d = distance(i)
            guard d < far else { continue }
            let alpha = max(0, (d - near) / (far - near))
            // Soft edges: take the background colour out of the mix, or a white rim stays behind.
            for c in 0..<3 {
                let own = Double(p[i * 4 + c]) - (1 - alpha) * bg[c]
                p[i * 4 + c] = UInt8(min(max(own, 0), alpha * 255))
            }
            p[i * 4 + 3] = UInt8(alpha * 255)
        }
        return context.makeImage()
    }

    private static func lift(_ image: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        guard (try? handler.perform([request])) != nil, let found = request.results?.first, !found.allInstances.isEmpty,
              let buffer = try? found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: false)
        else { return nil }
        let picture = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(picture, from: picture.extent)
    }
}
