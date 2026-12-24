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

    /// The height of the curve of a line typed that says `structure`, with
    /// its names given their values, or why it has none. An expression is the
    /// height over one of its free names (`variable(among:)`). An equation
    /// `y = …` is the height its right side gives, the same everywhere when
    /// that side has no free name, and a definition `f(x) := …` of a
    /// function of one name is the height it gives over that name. Any other
    /// name free in it needs a value first.
    public static func height(of structure: Structure) throws(PlotRefusal) -> CurveHeight {
        var expression = structure
        var isEquation = false
        var parameter: Name?
        if case .operation(let head, let sides) = structure {
            if head == .equation, sides[0] == .name(upward) {
                (expression, isEquation) = (sides[1], true)
            } else if head == .define, case .function(_, let names) = sides[0], names.count == 1,
                case .name(let name) = names[0]
            {
                (expression, parameter) = (sides[1], name)
            }
        }
        let names = expression.freeNames
        guard Operation.Target.expression.holds(expression, freeNames: names), !isEquation || !names.contains(upward)
        else { throw .notAHeight }
        guard let variable = parameter ?? variable(among: names) else {
            guard isEquation else { throw .noFreeName }
            return CurveHeight(expression: expression, variable: nil)
        }
        return try height(expression, names, over: variable)
    }

    /// The height of the curve of a line that shows `answer`, worked out
    /// from a question in which `names` are free, or why it has none. It is
    /// over one of the question's names, as the answer may have lost it: the
    /// derivative of `3x` is 3 everywhere. An answer with no free name is
    /// such a height only over `differentiated`, the name the question
    /// differentiates by if that is all it does, as that of `x + c` is 1
    /// over x whatever c is, or over the question's one name.
    public static func height(
        ofAnswer answer: Structure, toQuestionIn names: [Name], by differentiated: Name? = nil
    ) throws(PlotRefusal) -> CurveHeight {
        let left = answer.freeNames
        guard Operation.Target.expression.holds(answer, freeNames: left) else { throw .notAHeight }
        guard left.isEmpty else {
            return try height(answer, left, over: variable(among: names.isEmpty ? left : names)!)
        }
        guard let level = differentiated ?? (names.count == 1 ? names[0] : nil) else { throw .noFreeName }
        return CurveHeight(expression: answer, variable: level)
    }

    /// What is 0 along the curve of an equation in x and y that is no height,
    /// as `x² + y² = 4`: its left side less its right. It is `nil` for a line
    /// that has a height, or would with values for its names, which keeps that
    /// curve. It is an error where the line has neither, and where a name that
    /// is not x or y is free.
    public static func difference(of structure: Structure) throws(PlotRefusal) -> Structure? {
        do throws(PlotRefusal) {
            _ = try height(of: structure)
            return nil
        } catch {
            guard error == .notAHeight else { return nil }
        }
        let names = structure.freeNames
        guard case .operation(.equation, let sides) = structure, axes.contains(where: names.contains),
            sides.allSatisfy({ Operation.Target.expression.holds($0, freeNames: $0.freeNames) })
        else { throw .notAHeight }
        let others = names.filter { !axes.contains($0) }
        guard others.isEmpty else { throw .withoutValues(others, over: axes[0]) }
        let less = Structure.operation(.mul, [.whole(WholeNumber(digits: "1", isNegative: true)!), sides[1]])
        return .operation(.add, [sides[0], less])
    }

    private static func height(
        _ expression: Structure, _ names: [Name], over variable: Name
    ) throws(PlotRefusal) -> CurveHeight {
        let others = names.filter { $0 != variable }
        guard others.isEmpty else { throw .withoutValues(others, over: variable) }
        return CurveHeight(expression: expression, variable: variable)
    }

    /// The name of `names` a curve is drawn over: x if it is one of them,
    /// otherwise t, otherwise θ, otherwise the last in alphabetical order.
    public static func variable(among names: [Name]) -> Name? {
        usual.first(where: names.contains) ?? names.max { $0.text < $1.text }
    }

    /// The names Plot never gives a value: x and y, which are what the
    /// graph's axes are.
    public static let axes = [usual[0], upward]

    private static let usual = [Name("x")!, Name("t")!, Name("θ")!]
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
    /// expression, or `nil` for a height that is the same everywhere and over
    /// no name.
    public let variable: Name?
}

/// Why a line has no curve.
public enum PlotRefusal: Error, Hashable, Sendable {
    /// It is not an expression, an equation of y that has it alone on the
    /// left, or a definition of a function of one name.
    case notAHeight
    /// It is an expression with no free name, so it is one number.
    case noFreeName
    /// It is drawn over the name `over`, and these other names are free in
    /// it, in the order they first appear. Plot gives each a value, unless
    /// one of the reasons below stands against it.
    case withoutValues([Name], over: Name)
    /// The name has no value and is x or y (`Plot.axes`).
    case isAnAxis(Name)
    /// The name has no value above the line, and a line below defines it.
    case definedBelow(Name)
    /// The name has no value, and with one, a line another plotted line is
    /// drawn from would have no curve.
    case neededByAnother(Name)
    /// The name has no value, and with one, another line that now comes to
    /// something would be refused.
    case answersAnother(Name)
    /// The name has no value, and with one, the line would be refused: it, or
    /// a line it uses, differentiates or integrates by the name.
    case isAVariable(Name)
    /// The name has no value, and the worksheet has no room for a line that
    /// gives it one.
    case noRoom(Name)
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
        case .noFreeName: "This comes to one number, so it is not plotted."
        case .withoutValues(let names, _):
            names.map(\.text).joined(separator: ", ")
                + (names.count == 1
                    ? " has no value here. Plot this again to give it one."
                    : " have no value here. Plot this again to give each one.")
        case .isAnAxis(let name):
            "\(name.text) has no value here, and Plot gives none to x or y. Only one name can be plotted over."
        case .definedBelow(let name): "\(name.text) has no value here, as it is defined on a line below."
        case .neededByAnother(let name):
            "\(name.text) has no value here, and with one, another plotted line would lose its curve."
        case .answersAnother(let name):
            "\(name.text) has no value here, and with one, another line could not be worked out."
        case .isAVariable(let name):
            "\(name.text) has no value here, and cannot have one, as this differentiates or integrates by it."
        case .noRoom(let name): "\(name.text) has no value here, and this worksheet has no room for another line."
        case .notWorkedOut: "The right side is not worked out here. Type it on a line of its own to plot it."
        case .unchecked: "This answer was not checked, so it is not plotted."
        }
    }
}
