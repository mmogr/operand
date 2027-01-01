import ExpressionCore

/// What the engine gives for a request: one case, or several of which no two hold
/// together, and whether they are all there are.
///
/// Most answers are one case that holds always. What such a one gives, how it was
/// checked and what is said beside it are read straight from the result, by
/// `forms` and the properties after it (`LoneAnswer.swift`).
public struct EngineResult: Hashable, Sendable {
    /// At least one. One that holds always is the only one.
    public let cases: [Case]
    /// Whether the cases are all there are. Where they are not, nothing is said of
    /// the rest but that there are some, and no name stands for the answer.
    public let isWhole: Bool

    init(unchecked cases: [Case], isWhole: Bool) {
        self.cases = cases
        self.isWhole = isWhole
    }

    /// Where the letters have some values, what the answer is there.
    public struct Case: Hashable, Sendable {
        /// Where it holds, or `nil` for one that does always.
        public let condition: Condition?
        public let content: Content

        public init(_ content: Content, where condition: Condition? = nil) {
            self.condition = condition
            self.content = content
        }

        /// The sentences a case may give: how many solutions there are where none is
        /// listed, or that what was asked about has no value there.
        public static let sentences: Set<Sentence> = [.noSolution, .noRealSolution, .everyNumber, .notDefined]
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

extension EngineResult.Case {
    /// What a case gives.
    public enum Content: Hashable, Sendable {
        /// The forms, at least one, how they were checked and what is said
        /// beside them.
        case forms([EngineResult.Form], EngineResult.Check, EngineResult.Remark)
        /// One of `sentences`, which is an answer as any other: that there is no
        /// solution is true, and is no failure of the engine's.
        case sentence(Sentence)
    }
}
