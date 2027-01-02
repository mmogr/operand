import ExpressionCore

/// One row of the operation table (`OperationTable`): what an operation is
/// called on its badge, what it applies to, what it takes beside the
/// selection, and its worked examples.
public struct Operation: Sendable, Identifiable {
    public let id: OperationID
    /// The name on its badge. For an operation that takes a variable, the
    /// words before the variable's name: "Solve for" is shown as
    /// "Solve for x", or "Solve for x and y".
    public let name: String
    /// What a selection's meaning must be for the operation to apply to it.
    public let target: Target
    /// What the operation takes beside the selection, in order.
    public let parameters: [Parameter]
    /// What help shows, and what the tests run. The table's test fails on
    /// an operation with none.
    public let examples: [Example]

    /// What a selection's meaning must be. An expression is any meaning but
    /// an equation, an inequality, which no target takes, a definition, a
    /// list, a tuple or a matrix; a sum, a
    /// product or a power of matrices is an expression, worked out by the
    /// ordinary operations.
    public enum Target: Hashable, Sendable {
        /// An expression that is more than one number, name or constant.
        case compoundExpression
        /// Any expression.
        case expression
        /// An expression whose meaning is an operation of the head: a
        /// quotient for `.div`, or a template such as a sum.
        case head(Head)
        /// An expression whose meaning is a limit, from both sides or from
        /// one.
        case limit
        /// A matrix of any shape.
        case matrix
        /// A matrix with as many rows as columns.
        case squareMatrix
        /// An equation, or a system whose every row is one.
        case equations
        /// An expression in which no name is free, other than one whole
        /// number or decimal: one that has a decimal value to give.
        case closedExpression
    }

    /// What an operation takes beside the selection.
    public enum Parameter: Hashable, Sendable {
        /// A name free in the selection's meaning. The operation is offered
        /// once for each such name, and not at all when there is none.
        case variable
        /// What an equation or a system is solved for: a name, or two or more as a list. On
        /// an equation it is as `variable` is; a system is offered once, for the names
        /// `SystemLetters` picks, and any others can be chosen
        /// (`OperationTable.offer(toSolve:for:besides:)`).
        case unknowns
        /// How many significant digits a decimal result is given to. Its
        /// badge asks for `count`.
        case significantDigits(Int)
        /// The highest power of the variable a series is given to. Its
        /// badge asks for `count`.
        case order(Int)
        /// An expression put in place of the variable before it, the last
        /// parameter of an operation that takes one. Nothing in a selection
        /// gives one, so a tap on the badge asks for it (`Offer.replacing`).
        case replacement
    }

    /// A worked example: the meaning of a whole line, the arguments beside
    /// it, one for each parameter, and the result the engine is to give.
    public struct Example: Hashable, Sendable {
        public let input: Structure
        public let arguments: [Structure]
        public let result: Structure
    }
}

/// An operation's identifier. The raw value is the command the engine is
/// asked for: the name the engine trial's requests in `fixtures/trial.json`
/// give the operation, but for approximate, which the trial calls
/// `digits`, partial fractions, which it spells with a space, and row
/// reduction, which it calls `row reduce`.
public enum OperationID: String, Hashable, Sendable, CaseIterable {
    case simplify
    case expand
    case factor
    case partialFractions = "partial-fractions"
    case solve
    case differentiate
    case integrate
    case limit
    case sum
    case product
    case series
    case substitute
    case approximate
    case determinant
    case inverse
    case transpose
    case eigenvalues
    case rowReduce = "row-reduce"
}
