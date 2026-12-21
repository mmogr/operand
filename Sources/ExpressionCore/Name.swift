/// A name: a variable such as `x`, or a function such as `sin`. It is one
/// node however many letters it has, and two names side by side are two
/// nodes.
///
/// A name is 1 to `maximumLength` letters from a closed alphabet: the Latin
/// letters a to z and A to Z, and the Greek letters Α to Ω and α to ω, less
/// π, which is a `Constant`, and less Π and Σ, which sit beside the product
/// and sum signs. Nothing else, so no accented letter, no combining mark, no
/// mathematical letter such as 𝜋 or ℯ, and no letter of another script that
/// looks like one of these: each name has one spelling and one sequence of
/// bytes. Under the versioning policy in `TreeCoding.swift`, the alphabet
/// may grow within version 1 until the app's first release; after it, a
/// wider alphabet is a new version, since an older reader refuses the new
/// names.
public struct Name: Hashable, Sendable {
    /// The longest name, in letters: longer than any name a person types,
    /// short enough that no name fills a line.
    public static let maximumLength = 32

    public let text: String

    /// `nil` unless `text` is 1 to `maximumLength` letters of the alphabet.
    public init?(_ text: String) {
        let scalars = text.unicodeScalars
        guard (1...Self.maximumLength).contains(scalars.count), scalars.allSatisfy(Self.isInAlphabet) else {
            return nil
        }
        self.text = text
    }

    private static func isInAlphabet(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x41...0x5A, 0x61...0x7A: true
        // Α to Ω, where U+03A2 is not a letter, less Π and Σ; α to ω, less π.
        case 0x391...0x39F, 0x3A1, 0x3A4...0x3A9, 0x3B1...0x3BF, 0x3C1...0x3C9: true
        default: false
        }
    }
}
