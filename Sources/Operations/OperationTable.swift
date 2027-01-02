import ExpressionCore

/// What can be done to a selection: one row for each operation, in the
/// order its badges are offered. Badges, help and the tests are drawn from
/// it, and the engine is asked for an operation by its identifier.
///
/// An example is the engine trial's own request and answer, from
/// `fixtures/trial.json`, where the trial has one that fits the row, with
/// the answer's terms and factors in the order SymPy gives them, as the
/// engine's reply is compared with it form for form.
public enum OperationTable {
    public static let operations: [Operation] = [
        Operation(
            id: .simplify, name: "Simplify", target: .compoundExpression, parameters: [], examples: [simplified]),
        Operation(id: .expand, name: "Expand", target: .compoundExpression, parameters: [], examples: [expanded]),
        Operation(id: .factor, name: "Factor", target: .compoundExpression, parameters: [], examples: [factored]),
        Operation(
            id: .partialFractions, name: "Partial fractions in", target: .head(.div), parameters: [.variable],
            examples: [partialFractions]),
        Operation(
            id: .solve, name: "Solve for", target: .equations, parameters: [.unknowns],
            examples: [solved, solvedTwice, solvedTogether, solvedInLetters]),
        Operation(
            id: .differentiate, name: "Differentiate by", target: .expression, parameters: [.variable],
            examples: [differentiated]),
        Operation(
            id: .integrate, name: "Integrate by", target: .expression, parameters: [.variable],
            examples: [integrated]),
        Operation(id: .limit, name: "Limit", target: .limit, parameters: [], examples: [limited, fromTheRight]),
        Operation(id: .sum, name: "Sum", target: .head(.sum), parameters: [], examples: [summed]),
        Operation(id: .product, name: "Product", target: .head(.product), parameters: [], examples: [multiplied]),
        Operation(
            id: .series, name: "Series in", target: .compoundExpression, parameters: [.variable, .order(6)],
            examples: [series]),
        Operation(
            id: .substitute, name: "Substitute for", target: .expression, parameters: [.variable, .replacement],
            examples: [substituted]),
        Operation(
            id: .approximate, name: "Approximate", target: .closedExpression, parameters: [.significantDigits(10)],
            examples: [approximated]),
        Operation(
            id: .determinant, name: "Determinant", target: .squareMatrix, parameters: [], examples: [determinant]),
        Operation(id: .inverse, name: "Inverse", target: .squareMatrix, parameters: [], examples: [inverted]),
        Operation(id: .transpose, name: "Transpose", target: .matrix, parameters: [], examples: [transposed]),
        Operation(
            id: .eigenvalues, name: "Eigenvalues", target: .squareMatrix, parameters: [],
            examples: [eigenvalues, repeatedEigenvalue]),
        Operation(id: .rowReduce, name: "Row reduce", target: .matrix, parameters: [], examples: [rowReduced]),
    ]

    /// The trial's "simplify sin^2 x + cos^2 x".
    private static let simplified = Operation.Example(
        input: add(pow(call("sin", x), number(2)), pow(call("cos", x), number(2))), arguments: [],
        result: number(1))

    /// The trial's "expand (x+1)^10".
    private static let expanded = Operation.Example(
        input: pow(add(x, number(1)), number(10)), arguments: [],
        result: add(
            pow(x, number(10)), mul(number(10), pow(x, number(9))), mul(number(45), pow(x, number(8))),
            mul(number(120), pow(x, number(7))), mul(number(210), pow(x, number(6))),
            mul(number(252), pow(x, number(5))), mul(number(210), pow(x, number(4))),
            mul(number(120), pow(x, number(3))), mul(number(45), pow(x, number(2))), mul(number(10), x), number(1)))

    /// The trial's "factor x^6 - 1", its factors in the order SymPy gives
    /// them.
    private static let factored = Operation.Example(
        input: add(pow(x, number(6)), number(-1)), arguments: [],
        result: mul(
            add(x, number(-1)), add(x, number(1)), add(pow(x, number(2)), mul(number(-1), x), number(1)),
            add(pow(x, number(2)), x, number(1))))

    /// The trial's "partial fractions of 1/(x^3 - 1)", with the answer the
    /// engine writes: each term a quotient, its numerator's constant
    /// multiplied into the denominator.
    private static let partialFractions = Operation.Example(
        input: div(number(1), add(pow(x, number(3)), number(-1))), arguments: [x],
        result: add(
            div(
                add(mul(number(-1), x), number(-2)),
                add(mul(number(3), pow(x, number(2))), mul(number(3), x), number(3))),
            div(number(1), add(mul(number(3), x), number(-3)))))

    /// A root is given as an equation of the variable and the root.
    private static let solved = Operation.Example(
        input: .operation(.equation, [add(mul(number(2), x), number(3)), number(7)]), arguments: [x],
        result: .operation(.equation, [x, number(2)]))

    /// Several roots are a list of such equations, the least first.
    private static let solvedTwice = Operation.Example(
        input: .operation(.equation, [pow(x, number(2)), number(4)]), arguments: [x],
        result: .operation(
            .list, [.operation(.equation, [x, number(-2)]), .operation(.equation, [x, number(2)])]))

    /// Equations in several unknowns that hold together are a system, and so is what they
    /// come to.
    private static let solvedTogether = Operation.Example(
        input: system(add(x, y), number(3), add(x, mul(number(-1), y)), number(1)), arguments: [together],
        result: system(x, number(2), y, number(1)))

    /// A letter that is not solved for stays in the answer.
    private static let solvedInLetters = Operation.Example(
        input: system(add(x, y), name("s"), add(x, mul(number(-1), y)), name("d")), arguments: [together],
        result: system(
            x, div(add(name("d"), name("s")), number(2)),
            y, div(add(name("s"), mul(number(-1), name("d"))), number(2))))

    private static let together = Structure.operation(.list, [x, y])

    /// The trial's "differentiate x sin x", its terms in the order SymPy
    /// gives them.
    private static let differentiated = Operation.Example(
        input: mul(x, call("sin", x)), arguments: [x], result: add(mul(x, call("cos", x)), call("sin", x)))

    /// The trial's "integrate x^2", whose answer has no constant.
    private static let integrated = Operation.Example(
        input: pow(x, number(2)), arguments: [x], result: div(pow(x, number(3)), number(3)))

    /// The trial's "limit of sin x / x at 0".
    private static let limited = Operation.Example(
        input: .operation(.limit, [div(call("sin", x), x), x, number(0)]), arguments: [], result: number(1))

    /// The limit of 1/x at 0 from the right, whose two sides disagree.
    private static let fromTheRight = Operation.Example(
        input: .operation(.limitFromRight, [div(number(1), x), x, number(0)]), arguments: [],
        result: .constant(.infinity))

    /// The trial's "sum of k^2 from 1 to n", with the answer the engine
    /// writes, term by term.
    private static let summed = Operation.Example(
        input: .operation(.sum, [pow(k, number(2)), k, number(1), n]), arguments: [],
        result: add(div(pow(n, number(3)), number(3)), div(pow(n, number(2)), number(2)), div(n, number(6))))

    /// The product of k from 1 to n, n!. The trial has no product.
    private static let multiplied = Operation.Example(
        input: .operation(.product, [k, k, number(1), n]), arguments: [], result: .operation(.factorial, [n]))

    /// The trial's "series of e^x to x^6", about 0, with no remainder, its
    /// terms from the highest power down as the engine writes a sum.
    private static let series = Operation.Example(
        input: call("exp", x), arguments: [x, number(6)],
        result: add(
            div(pow(x, number(6)), number(720)), div(pow(x, number(5)), number(120)),
            div(pow(x, number(4)), number(24)), div(pow(x, number(3)), number(6)), div(pow(x, number(2)), number(2)),
            x, number(1)))

    /// x² + 3x with 2 in place of x. The trial has no substitution.
    private static let substituted = Operation.Example(
        input: add(pow(x, number(2)), mul(number(3), x)), arguments: [x, number(2)], result: number(10))

    /// The trial's "pi to 50 digits", to the 30 significant digits the
    /// engine sends a value that is not rational at; the app rounds it to the
    /// badge's 10 (DecimalForm).
    private static let approximated = Operation.Example(
        input: .constant(.pi), arguments: [number(10)],
        result: .decimal(WholeNumber(digits: "314159265358979323846264338328")!, scale: 29))

    /// The determinant of a 2×2 of names, ad − bc. The trial's is of a 3×3
    /// of names, among them `e` and `i`, which a row reads as constants.
    private static let determinant = Operation.Example(
        input: matrix([name("a"), name("b")], [name("c"), name("d")]), arguments: [],
        result: add(mul(name("a"), name("d")), mul(number(-1), name("b"), name("c"))))

    /// The trial's "inverse of a 3x3".
    private static let inverted = Operation.Example(
        input: tridiagonal, arguments: [],
        result: matrix(
            [div(number(3), number(4)), div(number(1), number(2)), div(number(1), number(4))],
            [div(number(1), number(2)), number(1), div(number(1), number(2))],
            [div(number(1), number(4)), div(number(1), number(2)), div(number(3), number(4))]))

    /// A 2×3 turned to a 3×2. The trial has no transpose.
    private static let transposed = Operation.Example(
        input: matrix([number(1), number(2), number(3)], [number(4), number(5), number(6)]), arguments: [],
        result: matrix([number(1), number(4)], [number(2), number(5)], [number(3), number(6)]))

    /// The trial's "eigenvalues of a 3x3", the least first.
    private static let eigenvalues = Operation.Example(
        input: tridiagonal, arguments: [],
        result: .operation(
            .list,
            [
                add(number(2), mul(number(-1), sqrt(number(2)))), number(2), add(sqrt(number(2)), number(2)),
            ]))

    /// An eigenvalue is given as often as its algebraic multiplicity.
    private static let repeatedEigenvalue = Operation.Example(
        input: matrix([number(2), number(1)], [number(0), number(2)]), arguments: [],
        result: .operation(.list, [number(2), number(2)]))

    /// The trial's "row-reduced form of a 3x3".
    private static let rowReduced = Operation.Example(
        input: matrix(
            [number(1), number(2), number(3)], [number(4), number(5), number(6)], [number(7), number(8), number(9)]),
        arguments: [],
        result: matrix(
            [number(1), number(0), number(-1)], [number(0), number(1), number(2)], [number(0), number(0), number(0)]))

    /// The trial's 3×3 with 2 down the diagonal and −1 beside it.
    private static let tridiagonal = matrix(
        [number(2), number(-1), number(0)], [number(-1), number(2), number(-1)], [number(0), number(-1), number(2)])

    // The spellings the examples are written in. The names are written as
    // the examples write them, though the lint asks for three letters.
    private static let x = Structure.name(Name("x")!)  // swiftlint:disable:this identifier_name
    private static let y = Structure.name(Name("y")!)  // swiftlint:disable:this identifier_name
    private static let k = Structure.name(Name("k")!)  // swiftlint:disable:this identifier_name
    private static let n = Structure.name(Name("n")!)  // swiftlint:disable:this identifier_name

    private static func number(_ value: Int) -> Structure {
        .whole(WholeNumber(digits: String(value.magnitude), isNegative: value < 0)!)
    }

    private static func call(_ function: String, _ argument: Structure) -> Structure {
        .function(Name(function)!, [argument])
    }

    private static func name(_ text: String) -> Structure { .name(Name(text)!) }
    /// Two equations, each by its two sides.
    private static func system(
        _ left: Structure, _ right: Structure, _ otherLeft: Structure, _ otherRight: Structure
    ) -> Structure {
        .operation(.system, [.operation(.equation, [left, right]), .operation(.equation, [otherLeft, otherRight])])
    }
    private static func matrix(_ rows: [Structure]...) -> Structure { .matrix(rows) }
    private static func sqrt(_ radicand: Structure) -> Structure { .operation(.sqrt, [radicand]) }
    private static func add(_ terms: Structure...) -> Structure { .operation(.add, terms) }
    private static func mul(_ factors: Structure...) -> Structure { .operation(.mul, factors) }
    private static func div(_ over: Structure, _ under: Structure) -> Structure { .operation(.div, [over, under]) }
    private static func pow(_ base: Structure, _ exponent: Structure) -> Structure {
        .operation(.pow, [base, exponent])
    }
}
