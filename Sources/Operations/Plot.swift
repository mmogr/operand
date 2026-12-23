import ExpressionCore

/// Plot, the one entry of the operation table that asks the engine for no
/// result: its badge draws the curve of the line it is offered on and adds
/// no line. So it is not one of `operations`, each of which is a command of
/// the engine's (`OperationID`).
public struct Plot: Sendable {
    /// The name on its badge.
    public let name: String
    /// What help shows, and what the tests run.
    public let example: Structure

    /// The height of the curve of a line that says `structure`, with its
    /// names given their values, or why it has none. An expression in one
    /// free name is the height over that name. In a line typed, an equation
    /// `y = …` is the height its right side gives, the same everywhere when
    /// that side has no free name, and a definition `f(x) := …` of a
    /// function of one name is the height it gives over that name.
    public static func height(of structure: Structure, isTyped: Bool) throws(PlotRefusal) -> CurveHeight {
        var expression = structure
        var isEquation = false
        var parameter: Name?
        if isTyped, case .operation(let head, let sides) = structure {
            if head == .equation, sides[0] == .name(upward) {
                (expression, isEquation) = (sides[1], true)
            } else if head == .define, case .function(_, let names) = sides[0], names.count == 1,
                case .name(let name) = names[0]
            {
                (expression, parameter) = (sides[1], name)
            }
        }
        var names = expression.freeNames
        guard Operation.Target.expression.holds(expression, freeNames: names), !isEquation || !names.contains(upward)
        else { throw .notAHeight }
        if let parameter { names = [parameter] + names.filter { $0 != parameter } }
        guard names.count <= 1 else { throw .freeNames(names) }
        guard isEquation || !names.isEmpty else { throw .noFreeName }
        return CurveHeight(expression: expression, variable: names.first)
    }

    private static let upward = Name("y")!
}

extension OperationTable {
    /// The example is a parabola through −1 and 1.
    public static let plot = Plot(
        name: "Plot",
        example: .operation(
            .equation,
            [
                .name(Name("y")!),
                .operation(
                    .add,
                    [
                        .operation(.pow, [.name(Name("x")!), .whole(WholeNumber(digits: "2")!)]),
                        .whole(WholeNumber(digits: "1", isNegative: true)!),
                    ]),
            ]))
}

/// The height of a curve at each place across.
public struct CurveHeight: Hashable, Sendable {
    public let expression: Structure
    /// The name that is how far across, the only one that may be free in the
    /// expression, or `nil` when none is.
    public let variable: Name?
}

/// Why a line has no curve.
public enum PlotRefusal: Error, Hashable, Sendable {
    /// It is not an expression, an equation of y that has it alone on the
    /// left, or a definition of a function of one name.
    case notAHeight
    /// It is an expression with no free name, so it is one number.
    case noFreeName
    /// More than one name is free in it: these, in the order they first
    /// appear.
    case freeNames([Name])
    /// Its right side holds a template the engine works out
    /// (`Structure.holdsAWorkedTemplate`), and the line asks nothing, so it
    /// has no answer to draw.
    case notWorkedOut
    /// Its answer is an antiderivative the engine did not check.
    case unchecked

    /// What the line says when its curve is not drawn.
    public var sentence: String {
        switch self {
        case .notAHeight: "Only an expression, a function of one name, or y = an expression without y, can be plotted."
        case .noFreeName: "This has no name without a value, so it is not plotted."
        case .freeNames(let names):
            "This has \(names.count) names without a value, \(names.map(\.text).joined(separator: ", ")). "
                + "Only one can be plotted over."
        case .notWorkedOut: "The right side is not worked out here. Type it on a line of its own to plot it."
        case .unchecked: "This answer was not checked, so it is not plotted."
        }
    }
}
