import ExpressionCore

/// What Plot draws of an equation or an inequality in x and y that gives no
/// height, as `x² + y² = 4` or `y < x + 1`.
public struct CurvePlane: Hashable, Sendable {
    /// It is 0 where the two sides are equal, and below 0 where an inequality
    /// holds.
    public let expression: Structure
    /// The relation of an inequality, or `nil` for an equation.
    public let comparison: Comparison?
}

extension Plot {
    /// What is drawn of `structure`: its left side less its right, or the right
    /// less the left where the left is to be the greater. It is `nil` for a line
    /// that has a height, or would with values for its names, which keeps that
    /// curve. It is an error where the line has neither, and where a name that
    /// is not x or y is free.
    public static func plane(of structure: Structure) throws(PlotRefusal) -> CurvePlane? {
        do throws(PlotRefusal) {
            _ = try height(of: structure)
            return nil
        } catch {
            guard error == .notAHeight else { return nil }
        }
        return try places(of: structure)
    }

    /// What is drawn of `structure` where it has no height, and of a row of a system
    /// though it may have one, as `y = 2x`: each row is then drawn over x and y, and
    /// where it is true.
    public static func places(of structure: Structure) throws(PlotRefusal) -> CurvePlane {
        let names = structure.freeNames
        guard case .operation(let head, let sides) = structure, head == .equation || head.comparison != nil,
            axes.contains(where: names.contains),
            sides.allSatisfy({ Operation.Target.expression.holds($0, freeNames: $0.freeNames) })
        else { throw .notAHeight }
        let others = names.filter { !axes.contains($0) }
        guard others.isEmpty else { throw .withoutValues(others, over: axes[0]) }
        let isGreater = head.comparison?.pointsUp == false
        let (one, other) = isGreater ? (sides[1], sides[0]) : (sides[0], sides[1])
        let less = Structure.operation(.mul, [.whole(WholeNumber(digits: "1", isNegative: true)!), other])
        return CurvePlane(expression: .operation(.add, [one, less]), comparison: head.comparison)
    }
}
