import SwiftUI

/// A drawing read back by its colours, at places given in points.
struct Pixels {
    private let bytes: [UInt8]
    private let width: Int
    private let height: Int
    private let scale: Double

    init?(_ image: CGImage, scale: Double) {
        (width, height, self.scale) = (image.width, image.height, scale)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
    }

    private struct Ink {
        let red: Int
        let green: Int
        let blue: Int
    }

    private func has(in area: CGRect, _ test: (Ink) -> Bool) -> Bool {
        let across = max(0, Int(area.minX * scale))..<max(1, min(width, Int((area.maxX * scale).rounded(.up))))
        let down = max(0, Int(area.minY * scale))..<max(1, min(height, Int((area.maxY * scale).rounded(.up))))
        return down.contains { row in
            across.contains { column in
                let start = (row * width + column) * 4
                return test(Ink(red: Int(bytes[start]), green: Int(bytes[start + 1]), blue: Int(bytes[start + 2])))
            }
        }
    }

    private static func about(_ place: CGPoint) -> CGRect {
        CGRect(x: place.x - 1, y: place.y - 1, width: 2, height: 2)
    }

    /// Whether the first style's colour is within a point of `place`.
    func isAmber(near place: CGPoint) -> Bool {
        has(in: Self.about(place)) { $0.red > 200 && $0.green > 130 && $0.blue < 120 }
    }

    /// Whether the second style's colour is in `area`.
    func hasBlue(in area: CGRect) -> Bool {
        has(in: area) { $0.blue > 160 && $0.red < 100 }
    }

    /// Whether the fifth style's colour is in `area`.
    func hasViolet(in area: CGRect) -> Bool {
        has(in: area) { $0.blue > 200 && (120..<170).contains($0.red) && (110..<160).contains($0.green) }
    }

    /// Whether the sixth style's colour is in `area`.
    func hasPink(in area: CGRect) -> Bool {
        has(in: area) { $0.red > 180 && (60..<110).contains($0.green) && (100..<160).contains($0.blue) }
    }

    /// Whether `place` has the second style's colour as a region does, thinly
    /// over the ground.
    func isShaded(at place: CGPoint) -> Bool {
        has(in: CGRect(x: place.x, y: place.y, width: 0.5, height: 0.5)) {
            $0.blue > $0.red + 20 && $0.blue < 110
        }
    }

    /// Whether an axis is within a point of `place`.
    func isGrey(near place: CGPoint) -> Bool {
        has(in: Self.about(place)) { $0.red > 90 && abs($0.red - $0.blue) < 12 }
    }

    /// Whether a label's ink is in `area`: brighter than a grid line.
    func hasText(in area: CGRect) -> Bool {
        has(in: area) { $0.red > 120 && abs($0.red - $0.blue) < 12 }
    }

    /// Whether the ground's colour, or one as dark, is in `area`.
    func hasGround(in area: CGRect) -> Bool {
        has(in: area) { max($0.red, $0.green, $0.blue) < 50 }
    }

    /// Whether the ink of a traced point's readout is in `area`: whiter than
    /// anything else drawn.
    func hasWhite(in area: CGRect) -> Bool {
        has(in: area) { min($0.red, $0.green, $0.blue) > 235 }
    }
}
