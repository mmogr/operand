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
    /// answer. `nil` for any other.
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

        /// Whether the remark comes before the form, as the start of a
        /// sentence the form ends, rather than after it as its own.
        public var leads: Bool { self == .everyNumberExcept }

        /// The remark, as it is shown.
        public var text: String {
            switch self {
            case .everyNumberExcept: "Every number except"
            case .realSolutionsOnly: "Only the real solutions are listed. There may be complex ones."
            }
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
        /// is shown, rather than exact.
        public let isApproximate: Bool

        public init(_ expression: Structure, isApproximate: Bool = false) {
            self.expression = expression
            self.isApproximate = isApproximate
        }
    }
}
