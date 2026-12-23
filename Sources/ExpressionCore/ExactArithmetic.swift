/// The native arithmetic: a structure made only of whole numbers, decimals,
/// sums, products, quotients and powers is worked out exactly, without the
/// engine (ADR 0002). Negation and subtraction reach it as a product by −1
/// or a negative number, and brackets as nesting, since that is how a row
/// reads (`ReadingRule.sign`, `ReadingRule.subtraction`).
///
/// Its cost grows with the number of digits. Ordinary input, such as the
/// product of the whole numbers from 1 to 100, is instant, but near the
/// bounds it can take a fraction of a second in a release build and several
/// seconds in a debug build. On a Mac, a greatest common divisor of two
/// 10,000-digit numbers took 0.11 s in release and 2.5 s in debug, and a
/// sum of 60 fractions with 80-digit parts 0.53 s and 11.7 s. Callers keep
/// it off the main thread, but for one short number, which is only read.
///
/// A decimal is the fraction it writes exactly, so `0.1 + 0.2` is `3/10`.
/// A factorial, a root, an angle in degrees, a name, a constant, a
/// function, an equation, a matrix and every other head need the engine,
/// and so does the whole structure when any part of it does. That is found
/// before anything is worked out, so nothing symbolic is attempted, and
/// `x + 1/0` is left to the engine. A power whose exponent is not whole
/// needs the engine too, which is found only once the exponent is worked
/// out; so for the rest the answer is the first refusal met, working from
/// left to right: `1/0 + 2^(1/2)` is a division by zero, and
/// `2^(1/2) + 1/0` needs the engine.
extension Structure {
    /// The number the structure works out to, in lowest terms, or why the
    /// native arithmetic gives none.
    public func exactValue() throws(ArithmeticRefusal) -> Fraction {
        try exactValue(stoppingWhen: { false })
    }

    /// The number the structure works out to, as `exactValue()` gives it,
    /// or `.stopped` once `stop` is true: it is asked before each part is
    /// worked out, so whoever asks, such as a task that may be cancelled,
    /// can end a long working out between one step and the next.
    public func exactValue(stoppingWhen stop: () -> Bool) throws(ArithmeticRefusal) -> Fraction {
        try checkNative(depth: 0)
        return try value(stop)
    }

    /// Refuses the structure unless every part of it is native, or when it
    /// is deeper than reading builds one.
    private func checkNative(depth: Int) throws(ArithmeticRefusal) {
        guard depth <= Self.maximumDepth else { throw .tooLarge }
        switch self {
        case .whole, .decimal: return
        case .operation(let head, let children)
        where [.add, .mul, .div, .pow].contains(head) && head.takes(children.count):
            for child in children { try child.checkNative(depth: depth + 1) }
        default: throw .needsEngine
        }
    }

    /// The number of a structure `checkNative` passed.
    private func value(_ stop: () -> Bool) throws(ArithmeticRefusal) -> Fraction {
        guard !stop() else { throw .stopped }
        switch self {
        case .whole(let number): return try Fraction(number)
        case .decimal(let unscaled, let scale): return try Fraction(unscaled, scale: scale)
        case .operation(.add, let terms):
            var sum = try terms[0].value(stop)
            for term in terms.dropFirst() { sum = try sum.adding(term.value(stop)) }
            return sum
        case .operation(.mul, let factors):
            var product = try factors[0].value(stop)
            for factor in factors.dropFirst() { product = try product.multiplied(by: factor.value(stop)) }
            return product
        case .operation(.div, let parts): return try parts[0].value(stop).divided(by: parts[1].value(stop))
        case .operation(.pow, let parts): return try parts[0].value(stop).raised(to: parts[1].value(stop))
        default: throw .needsEngine
        }
    }
}
