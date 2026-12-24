/// What the keypad shows of its keys: the two rows above the digits, or, for
/// the letters, all but its last row.
public enum KeypadTab: Hashable, Sendable, CaseIterable {
    /// Fractions, powers, roots, brackets and the commonest constants.
    case basic
    /// Integrals, derivatives, limits, sums, a matrix, and what starts the
    /// definition of a function.
    case calculus
    /// The trigonometric and hyperbolic functions and their inverses.
    case trigonometry
    /// The other functions, and the section divider.
    case more
    /// The letters, in place of the digits too.
    case letters
}
