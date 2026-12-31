/// The characters `MathLayout` sets, and the glyph each is drawn with.
///
/// A maths font has no italic face: an italic letter is a glyph of its own
/// in Unicode's Mathematical Alphanumeric Symbols, as 𝑥 (U+1D465) for x,
/// and the one italic h, which Unicode placed earlier, is ℎ (U+210E).
enum GlyphRepertoire {
    /// The letters a name may hold (`ExpressionCore.Name`'s alphabet), and
    /// π, Π and Σ, which it leaves out.
    static let letters: [Character] =
        scalars(0x41...0x5A) + scalars(0x61...0x7A) + scalars(0x391...0x3A1)
        + scalars(0x3A3...0x3A9) + scalars(0x3B1...0x3C9)

    /// Every upright character layout sets: digits, the decimal point, the
    /// operators, `=`, `:=`, the signs of an inequality, ≈, the factorial and degree marks, the comma, the round
    /// and square brackets, the brace of a system and bar, the radical sign, the arrow of a limit, ∞
    /// and the constants, and every letter, for function names, `lim` and the
    /// `d` of a derivative.
    static let upright: [Character] = Array("0123456789.+\u{2212}×÷=<>≤≥≈:!°,()[]{|√→∞π") + letters

    /// The glyph `character` is drawn with in italic: its mathematical italic
    /// form, for a Latin or Greek letter; itself, for anything else.
    static func italic(_ character: Character) -> Character {
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else {
            return character
        }
        let value = scalar.value
        let italic: UInt32? =
            switch value {
            case 0x68: 0x210E
            case 0x41...0x5A: 0x1D434 + value - 0x41
            case 0x61...0x7A: 0x1D44E + value - 0x61
            case 0x391...0x3A9: 0x1D6E2 + value - 0x391
            case 0x3B1...0x3C9: 0x1D6FC + value - 0x3B1
            default: nil
            }
        return italic.flatMap(Unicode.Scalar.init).map(Character.init) ?? character
    }

    private static func scalars(_ range: ClosedRange<UInt32>) -> [Character] {
        range.compactMap(Unicode.Scalar.init).map(Character.init)
    }
}
