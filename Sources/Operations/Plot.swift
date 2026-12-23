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
    /// free name is the height over that name. An equation `y = …`, for a
    /// line that `mayBeAnEquation`, is the height its right side gives, and
    /// is the same everywhere when that side has no free name.
    public static func height(
        of structure: Structure, mayBeAnEquation: Bool
    ) throws(PlotRefusal) -> CurveHeight {
        var expression = structure
        var isEquation = false
        if mayBeAnEquation, case .operation(.equation, let sides) = structure, sides[0] == .name(upward) {
            (expression, isEquation) = (sides[1], true)
        }
        let names = expression.freeNames
        guard Operation.Target.expression.holds(expression, freeNames: names), !isEquation || !names.contains(upward)
        else { throw .notAHeight }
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
    /// The name that is how far across, the only one free in the
    /// expression, or `nil` when none is.
    public let variable: Name?
}

/// Why a line has no curve.
public enum PlotRefusal: Error, Hashable, Sendable {
    /// It is neither an expression nor an equation of y that has it alone on
    /// the left.
    case notAHeight
    /// It is an expression with no free name, so it is one number.
    case noFreeName
    /// More than one name is free in it: these, in the order they first
    /// appear.
    case freeNames([Name])

    /// What the line says when its curve is not drawn.
    public var sentence: String {
        switch self {
        case .notAHeight: "Only an expression, or y = an expression without y, can be plotted."
        case .noFreeName: "This has no name without a value, so it is not plotted."
        case .freeNames(let names):
            "This has \(names.count) names without a value, \(names.map(\.text).joined(separator: ", ")). "
                + "Only one can be plotted over."
        }
    }
}
