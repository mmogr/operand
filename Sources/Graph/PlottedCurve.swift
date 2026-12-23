import ExpressionCore

/// A curve the graph is asked to draw: which it is, how it is told from the
/// others, and what it is the height of.
public struct PlottedCurve: Identifiable, Hashable, Sendable {
    /// Which curve it is, however what it draws changes.
    public let id: Int
    public let style: CurveStyle
    /// The line it is of, as typed, whatever values its names have.
    public let line: ExpressionTree
    /// What it draws, or `nil` while a value it uses is worked out.
    public let height: Height?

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

    public init(id: Int, style: CurveStyle, line: ExpressionTree, height: Height?) {
        self.id = id
        self.style = style
        self.line = line
        self.height = height
    }
}
