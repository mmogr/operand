import ExpressionCore

/// What the engine gives for a request: the result's forms, and whether it
/// was checked.
public struct EngineResult: Hashable, Sendable {
    /// The forms of the result, at least one: first the one the engine
    /// gave, then others of the same value, such as its decimal, in the
    /// order a tap on the result turns through them.
    public let forms: [Form]
    /// Whether the engine checked the result: a solution substituted back,
    /// an antiderivative differentiated and compared. A result that fails
    /// its check is never given; the engine says so in a sentence instead.
    public let checked: Bool

    public init(_ form: Form, otherForms: [Form] = [], checked: Bool) {
        forms = [form] + otherForms
        self.checked = checked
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
