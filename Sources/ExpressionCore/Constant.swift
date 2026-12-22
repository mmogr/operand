/// A named constant: π, e, i or ∞, or any whole number. It is a kind of node
/// of its own, not a name that happens to be spelt the same, because what
/// it is does not depend on any definition: the letter `e` in a row is a
/// name, and Euler's number is this.
///
/// The raw value is the constant's spelling in the encoded form, which is
/// the one `fixtures/trial.json` gives it.
public enum Constant: String, Hashable, Sendable, CaseIterable {
    /// Named as everyone writes it, though the lint asks for three letters.
    case pi  // swiftlint:disable:this identifier_name
    /// Euler's number.
    case euler = "e"
    /// The square root of -1.
    case imaginaryUnit = "i"
    case infinity
    /// Any whole number: the k of a family of solutions, as `x = kπ`. No key
    /// types it; the engine gives it. It is no name, so nothing defines it,
    /// puts a value in its place or takes it for a name free in a line, and
    /// where a result is shown it is written as a letter the worksheet does
    /// not use (`Structure.naming(wholeNumber:)`).
    case wholeNumber = "whole-number"
}
