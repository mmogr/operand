import ExpressionCore

/// What the engine gives for a request: the result's forms, how it was
/// checked, and what is said beside it, if anything.
public struct EngineResult: Hashable, Sendable {
    /// The forms of the result, at least one: first the one the engine
    /// gave, then others of the same value, such as its decimal, in the
    /// order a tap on the result turns through them.
    public let forms: [Form]
    /// How the engine checked the result: a solution substituted back, an
    /// antiderivative differentiated and compared. A result that fails its
    /// check is never given; the engine says so in a sentence instead.
    public let check: Check
    /// What is said beside the result, for one that is not the whole
    /// answer, or that needs a word to be read: a family of solutions says
    /// what its k is. `nil` for any other.
    public let remark: Remark?

    public init(_ form: Form, otherForms: [Form] = [], check: Check, remark: Remark? = nil) {
        forms = [form] + otherForms
        self.check = check
        self.remark = remark
    }

    /// What is said beside a result, from a fixed table as a `Sentence` is:
    /// an engine names it by its raw value and supplies no text of its own.
    /// `SentenceTests` holds it to a sentence's shape.
    public enum Remark: String, Hashable, Sendable, CaseIterable {
        /// The equation was solved over the real numbers, as over the complex
        /// numbers it has no finite list of solutions the engine can give.
        case realSolutionsOnly = "real-solutions-only"
        /// Every number, real or complex, solves the equation but those the
        /// result's form lists, at which the equation as typed has no value:
        /// the form is what is left out, and not the solutions. An engine
        /// says it only of an equation it has shown to be true at the rest.
        case everyNumberExcept = "every-number-except"
        /// The form holds families of solutions, each with the constant for
        /// any whole number in it, as `x = kπ`: every whole number gives a
        /// solution, and the form holds every solution, real or complex.
        case anyWholeNumber = "any-whole-number"
        /// As `anyWholeNumber`, of the real solutions alone.
        case anyWholeNumberRealOnly = "any-whole-number-real-solutions-only"
        /// As `anyWholeNumber`, but that the whole number 0 gives no
        /// solution: the equation as typed has no value there.
        case anyWholeNumberButZero = "any-whole-number-except-zero"
        /// As `anyWholeNumberButZero`, of the real solutions alone.
        case anyWholeNumberButZeroRealOnly = "any-whole-number-except-zero-real-solutions-only"
        /// At some values of the names in the equation other than the one it
        /// was solved for, a solution in the form makes the equation as typed
        /// divide by 0, and is none: `x = a/3` of `a/x = 3` where a is 0. An
        /// engine says it too where it cannot tell whether there are any.
        case notWhereItDividesByZero = "not-where-it-divides-by-zero"
        /// At some values of those names a square root in the equation would
        /// have to be a number that is no square root, as a negative one is
        /// not, and a solution in the form is none: `x = a²` of `√x = a`
        /// where a is −2. An engine says it too where it cannot tell.
        case notWhereARootIsNegative = "not-where-a-root-is-negative"
        /// As both of those: `L = gT²/4π²` of `T = 2π√(L/g)` where g is 0,
        /// and where T is −1.
        case notWhereItDividesByZeroOrARootIsNegative = "not-where-it-divides-by-zero-or-a-root-is-negative"
        /// The form holds the first of the n solutions of an nth power equal
        /// to something, and the second for an even n, as the others are too
        /// long to give: `r = ³⁶⁰√(A/P) − 1` of `A = P(1 + r)³⁶⁰`.
        case othersLeftOut = "others-are-not-listed"
        /// As that and `notWhereItDividesByZero` both: `r = m·³⁶⁰√(A/P) − m`
        /// of `A = P(1 + r/m)³⁶⁰`, where m is 0.
        case othersLeftOutAndNotWhereItDividesByZero = "others-are-not-listed-and-not-where-it-divides-by-zero"

        /// Whether the remark comes before the form, as the start of a
        /// sentence the form ends, rather than after it as its own.
        public var leads: Bool { self == .everyNumberExcept }

        /// The remark, as it is shown. `wholeNumber` is the letter the form
        /// is shown with for any whole number, which a remark on a family
        /// of solutions names.
        public func text(wholeNumber: Name) -> String {
            let realOnly = "Only the real solutions are listed. There may be complex ones."
            let letter = wholeNumber.text
            return switch self {
            case .everyNumberExcept: "Every number except"
            case .realSolutionsOnly: realOnly
            case .anyWholeNumber: "Here \(letter) is any whole number."
            case .anyWholeNumberRealOnly: "Here \(letter) is any whole number. \(realOnly)"
            case .anyWholeNumberButZero: "Here \(letter) is any whole number except 0."
            case .anyWholeNumberButZeroRealOnly: "Here \(letter) is any whole number except 0. \(realOnly)"
            case .notWhereItDividesByZero: "A value that makes the equation divide by 0 is not a solution."
            case .notWhereARootIsNegative: "A value that needs a square root to be negative is not a solution."
            case .notWhereItDividesByZeroOrARootIsNegative:
                "A value that makes the equation divide by 0, or needs a square root to be negative, is not a solution."
            case .othersLeftOut, .othersLeftOutAndNotWhereItDividesByZero: leftOut
            }
        }

        /// What is said where solutions are left out, of this case or the
        /// one that says it of a value that divides by 0 too.
        private var leftOut: String {
            let others = "There are other solutions, which are not listed."
            return self == .othersLeftOut
                ? others : "\(others) A value that makes the equation divide by 0 is not a solution."
        }
    }

    /// How a result was checked. The raw value is how the encoded form
    /// writes it.
    public enum Check: String, Hashable, Sendable, CaseIterable {
        /// Nothing in it was checked.
        case unchecked = "no"
        /// Each check passed as the engine simplified the difference that
        /// should be zero to zero.
        case symbolic = "symbolically"
        /// At least one check passed only where the engine worked the
        /// difference out at points, to its stated tolerance, as it could
        /// not simplify it to zero.
        case numeric = "numerically"
    }

    /// One form of a result, as the engine gives it. It is not
    /// ExpressionCore's `ResultForm`, which is a form the app works out
    /// itself.
    public struct Form: Hashable, Sendable {
        public let expression: Structure
        /// Whether the form is a decimal approximation, marked ≈ where it
        /// is shown, rather than exact. Of solutions, it says that one or
        /// more is rounded: those that hold a decimal, as in such a form an
        /// engine writes an exact one with none.
        public let isApproximate: Bool

        public init(_ expression: Structure, isApproximate: Bool = false) {
            self.expression = expression
            self.isApproximate = isApproximate
        }
    }
}
