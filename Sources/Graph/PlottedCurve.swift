import EngineInterface
import ExpressionCore
import SwiftUI

/// A curve the graph is asked to draw: which it is, how it is told from the
/// others, and what it is of: a height at each place across, or an equation or
/// an inequality in x and y.
public struct PlottedCurve: Identifiable, Hashable, Sendable {
    /// Which curve it is, however what it draws changes.
    public let id: Int
    public let style: CurveStyle
    /// The line it is of, or the row of a system, as typed, whatever values its names have.
    public let line: ExpressionTree
    /// The height it draws, or `nil` where it has none: it is of a plane, or a
    /// value it uses is being worked out.
    public let height: Height?
    /// The equation or the inequality it draws, if it is of one.
    public let plane: Plane?

    /// The height of a curve at each place across.
    public struct Height: Hashable, Sendable {
        public let expression: Structure
        /// The name that is how far across, or `nil` for a height that is
        /// the same everywhere.
        public let variable: Name?
        /// Whether the expression holds an approximate answer, so that no
        /// point of the curve is known exactly.
        public let isApproximate: Bool

        public init(_ expression: Structure, over variable: Name?, isApproximate: Bool = false) {
            self.expression = expression
            self.variable = variable
            self.isApproximate = isApproximate
        }
    }

    /// What is drawn of an equation or an inequality in x and y.
    public struct Plane: Hashable, Sendable {
        /// It is 0 along the curve, and below 0 where an inequality holds.
        public let expression: Structure
        /// The relation of an inequality, whose region is shaded, or `nil` for an
        /// equation.
        public let comparison: Comparison?

        public init(_ expression: Structure, comparison: Comparison?) {
            self.expression = expression
            self.comparison = comparison
        }
    }

    public init(id: Int, style: CurveStyle, line: ExpressionTree, height: Height?, plane: Plane? = nil) {
        self.id = id
        self.style = style
        self.line = line
        self.height = height
        self.plane = plane
    }

    /// The line it is drawn with: its style's, but for the edge of a region,
    /// whose dash says whether the edge is in it.
    var stroke: StrokeStyle { plane?.comparison.map(CurveStyle.edge) ?? style.stroke }
}

/// A system of equations whose rows are among the curves a graph is asked to draw.
public struct PlottedSystem: Identifiable, Hashable, Sendable {
    /// Which it is, however its rows change: a number no curve has.
    public let id: Int
    /// Its rows that are drawn, two or more, by `PlottedCurve.id`.
    public let curves: [Int]
    /// What asks for its solutions, which are where the rows cross.
    public let request: EngineRequest

    public init(id: Int, curves: [Int], request: EngineRequest) {
        (self.id, self.curves, self.request) = (id, curves, request)
    }
}
