import CoreGraphics
import Foundation
import ImageIO

/// A layer's pixels as a PNG in sRGB, eight bits a channel, with the colour
/// not multiplied by the coverage, so what is written is what is read back.
enum Picture {
    static func write(_ pixels: [UInt8], to file: URL) throws {
        let unwritten = CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file.path])
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let provider = CGDataProvider(data: Data(pixels) as CFData),
            let image = CGImage(
                width: Layer.size, height: Layer.size, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: Layer.size * 4, space: space,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent),
            let destination = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil)
        else { throw unwritten }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw unwritten }
    }

    /// The pixels `file` holds, or nil where it is not there or is of another form.
    static func read(_ file: URL) -> [UInt8]? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            image.width == Layer.size, image.height == Layer.size,
            image.bitsPerComponent == 8, image.bitsPerPixel == 32, image.bytesPerRow == Layer.size * 4,
            image.alphaInfo == .last, image.colorSpace?.name == CGColorSpace.sRGB,
            let data = image.dataProvider?.data
        else { return nil }
        return [UInt8](data as Data)
    }
}
