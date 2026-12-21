/// Why the native arithmetic gives no number for a structure.
public enum ArithmeticRefusal: Error, Hashable, Sendable {
    /// The structure holds something other than whole numbers, decimals,
    /// the four operations and whole-number powers, or a power whose
    /// exponent is not whole, as `2^(1/2)`. The engine works it out.
    case needsEngine
    /// A division, or a negative power, of zero.
    case divisionByZero
    /// A numerator or a denominator, of the answer or of a step on the way
    /// to it, would have more than `Fraction.maximumDigits` digits; or the
    /// structure is deeper than `Structure.maximumDepth`.
    case tooLarge
    /// The working out was stopped before it had an answer, as its caller
    /// asked (`Structure.exactValue(stoppingWhen:)`).
    case stopped
}
