/// A whole number of any size, held as its decimal digits and a sign, so no
/// number is ever rounded or overflows: `100!`'s 158 digits are held as
/// exactly as `7`. Reading a row never does arithmetic, so digits and a
/// sign are all a number needs.
public struct WholeNumber: Hashable, Sendable {
    /// Whether the number is below zero; never true of zero.
    public let isNegative: Bool
    /// The digits of its size, with no leading zero unless the number is 0.
    public let digits: String

    /// The number written in `digits`, with leading zeros taken off; `nil`
    /// unless `digits` is one or more of 0 to 9.
    public init?(digits: String, isNegative: Bool = false) {
        guard !digits.isEmpty, digits.utf8.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else {
            return nil
        }
        let trimmed = String(digits.drop { $0 == "0" })
        self.digits = trimmed.isEmpty ? "0" : trimmed
        self.isNegative = isNegative && !trimmed.isEmpty
    }

    /// The number in decimal, with `-` before a negative one.
    public var text: String { (isNegative ? "-" : "") + digits }
}
