/// An expression's structure, read from the tree that holds what was typed:
/// what each operator joins and where each number ends. It is what crosses
/// to the engine, in the encoded form `fixtures/trial.json` uses (see
/// `StructureCoding.swift`), and has no identities. ADR 0008 records why
/// there are two shapes.
public indirect enum Structure: Hashable, Sendable {
    /// A whole number, of any size and either sign.
    case whole(WholeNumber)
    /// An exact decimal: `unscaled` times ten to the power `-scale`, so
    /// `1.50` is 150 with a scale of 2. It is never a floating-point value.
    case decimal(WholeNumber, scale: Int)
    case name(Name)
    case constant(Constant)
    /// An operation of the encoded form, with its children in order.
    case operation(Head, [Structure])
    /// A named function applied to its arguments, written with the
    /// function's name as its head, as `["sin", "x"]`.
    case function(Name, [Structure])
    /// A matrix, by rows, each as long as the first. The tree holds one of
    /// up to `MatrixCells.maximumRows` by `MatrixCells.maximumColumns`.
    case matrix([[Structure]])
}

/// The heads of the encoded form other than a function's name, `constant`,
/// `decimal` and `matrix`. The raw value is the head as written.
public enum Head: String, Hashable, Sendable, CaseIterable {
    /// Two or more terms.
    case add
    /// Two or more factors.
    case mul
    /// A numerator and a denominator.
    case div
    /// A base and an exponent.
    case pow
    /// A radicand.
    case sqrt
    /// A radicand and an index.
    case root
    case abs
    case factorial
    /// A number, as an angle in degrees. Its form for the engine is the
    /// number times π/180 (`Structure.inRadians`).
    case degrees
    /// A left side and a right side.
    case equation = "eq"
    /// A left side and a right side: the left is less than the right. The left
    /// side of an inequality may be another that points the same way, and the
    /// two are then a chain (`Chain`).
    case less = "lt"
    /// As above, with the left greater.
    case greater = "gt"
    /// As above, with the left less than the right or equal to it.
    case lessOrEqual = "le"
    /// As above, with the left greater than the right or equal to it.
    case greaterOrEqual = "ge"
    /// What is defined, a name or a function and its parameters, and what
    /// it is defined as.
    case define
    /// Two or more items.
    case list
    /// Two or more items.
    case tuple
    /// Two or more equations, inequalities and chains that all hold at once:
    /// a system. A `list` is of things any of which may hold, as the answers
    /// of an equation are.
    case system
    /// An integrand and a variable, then a lower and an upper limit if the
    /// integral is definite.
    case integral
    /// A body, a variable, a lower and an upper limit.
    case sum
    /// A body, a variable, a lower and an upper limit.
    case product
    /// A body, a variable and the value it approaches, from both sides.
    case limit
    /// A body, a variable and the value it approaches from the left,
    /// through numbers below it.
    case limitFromLeft = "limit-left"
    /// A body, a variable and the value it approaches from the right,
    /// through numbers above it.
    case limitFromRight = "limit-right"
    /// A body and the variable it is differentiated by.
    case derivative
    /// The unknown of a matrix equation, in what Solve is asked for: its name,
    /// its rows and its columns.
    case matrixOf = "matrix-of"
    /// A number an answer leaves free, by its number in the answer (`ofAnswers`).
    case free
    /// Any whole number an answer has, by its number in the answer.
    case anyWhole = "whole-number"
    /// A solution, and one or more statements about the free and whole numbers in
    /// it, all of which are to hold.
    case holding = "where"
    /// Two sides that are not equal, as a statement of an answer says.
    case notEqual = "ne"

    /// The heads that stand in an answer alone, and are typed by no key. Three of
    /// them spell a name, so a structure read for anything else has a function by
    /// that name in their place (`Structure.decodeExpression(in:at:ofAnAnswer:)`),
    /// as an answer has where nothing but a function could be meant, so that what a
    /// person calls one changes nothing.
    public static let ofAnswers: Set<Self> = [.free, .anyWhole, .holding, .notEqual]

    /// The counts of children the head takes.
    var arities: ClosedRange<Int> {
        switch self {
        case .add, .mul, .list, .tuple, .system, .holding: 2...Int.max
        case .div, .pow, .root, .equation, .less, .greater, .lessOrEqual, .greaterOrEqual, .define, .derivative,
            .notEqual:
            2...2
        case .sqrt, .abs, .factorial, .degrees, .free, .anyWhole: 1...1
        case .integral: 2...4
        case .sum, .product: 4...4
        case .limit, .limitFromLeft, .limitFromRight, .matrixOf: 3...3
        }
    }

    /// Whether `count` children fit the head. An integral has two or four.
    func takes(_ count: Int) -> Bool {
        arities.contains(count) && (self != .integral || count != 3)
    }

    /// Every word the encoded form of what is typed uses as a head. A function
    /// with one of these names would read as that head, so reading refuses it; a
    /// head with a hyphen in it is no name, and no function is spelt as it.
    static let reserved: Set<String> = Set(
        allCases.filter { !ofAnswers.contains($0) }.map(\.rawValue) + ["constant", "decimal", "matrix"])
}
