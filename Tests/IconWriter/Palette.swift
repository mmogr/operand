/// The icon's colours, in sRGB, each channel from 0 to 255.
enum Palette {
    static let groundTop = SIMD3<Double>(0x26, 0x2A, 0x33)
    static let groundBottom = SIMD3<Double>(0x10, 0x11, 0x16)

    /// Brown, as black over the pale end of the line is green.
    static let shadow = SIMD3<Double>(0x2A, 0x10, 0x04)

    private static let start = SIMD3<Double>(0xFF, 0xE3, 0xAC)
    private static let middle = SIMD3<Double>(0xFF, 0xB5, 0x47)
    private static let end = SIMD3<Double>(0xFF, 0x6A, 0x3A)

    /// The line's colour `along` of the way from its lower right end, from 0
    /// to 1. It passes through the three colours, and its rate of change does
    /// not jump at the middle one, where a jump would show as a band.
    static func line(at along: Double) -> SIMD3<Double> {
        let first = middle - start
        let second = end - middle
        let through = (first + second) / 2
        return along < 0.5
            ? between(start, middle, leaving: first, arriving: through, at: along * 2)
            : between(middle, end, leaving: through, arriving: second, at: along * 2 - 1)
    }

    /// The cubic from `first` to `last` that has the two rates of change at its ends.
    private static func between(
        _ first: SIMD3<Double>, _ last: SIMD3<Double>, leaving: SIMD3<Double>, arriving: SIMD3<Double>, at part: Double
    ) -> SIMD3<Double> {
        let rest = 1 - part
        let ease = part * part * (3 - 2 * part)
        return first + (last - first) * ease + leaving * (part * rest * rest) - arriving * (part * part * rest)
    }
}
