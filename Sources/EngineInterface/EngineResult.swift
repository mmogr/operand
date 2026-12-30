import ExpressionCore

/// What the engine gives for a request: the result's forms, how it was
/// checked, what is said beside it, if anything, and where it holds, if not
/// wherever it has a value.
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
    /// what its k is. It says nothing beside any other.
    public let remark: Remark
    /// Where the result holds, or `nil` for one that does wherever it has a value.
    public let onlyWhere: Condition?

    public init(
        _ form: Form, otherForms: [Form] = [], check: Check, remark: Remark = [], onlyWhere: Condition? = nil
    ) {
        forms = [form] + otherForms
        self.check = check
        self.remark = remark
        self.onlyWhere = onlyWhere
    }

    /// How a result was checked. The raw value is how the encoded form
    /// writes it.
    public enum Check: String, Hashable, Sendable, CaseIterable {
        /// Nothing in it was checked.
        case unchecked = "no"
        /// Each check passed with nothing rounded in the result: the engine
        /// simplified the difference that should be zero to zero; or it
        /// undid the equation exactly, each function only at a value it
        /// takes, and the difference, worked out in decimals alone, was not
        /// told from zero.
        case symbolic = "symbolically"
        /// At least one check passed only where the engine worked the
        /// difference out at points, to its stated tolerance, as it could
        /// not simplify it to zero, or was of a solution given as a decimal, or
        /// held a definite integral to the same worked out in numbers.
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
