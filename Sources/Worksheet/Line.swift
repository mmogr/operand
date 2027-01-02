import ExpressionCore
import Operations

/// A line of a worksheet: its expression as typed, what it shows as or in
/// place of a result, and, if an operation's badge made it, the operation
/// and the line it came from.
public struct Line: Hashable, Sendable {
    public let id: LineID
    public internal(set) var expression: ExpressionTree
    /// The operation that made the line, or `nil` for a line typed.
    public let origin: Origin?
    /// Its result, what it waits for, or why it has none. Worked out again
    /// after every change to the worksheet.
    public internal(set) var state: LineState
    /// What the definitions above the line, in its section, give each name,
    /// for reading the line (`ExpressionTree.read(with:)`). Found again with
    /// its state.
    public internal(set) var names: [Name: NameMeaning] = [:]
    /// What the line says with its names given their values and its calls
    /// replaced: a name's definition its right side alone, a function's the
    /// whole of it. It is `nil` when the line does not read or a name it
    /// uses has no value. Found again with its state.
    var reading: Structure?
    /// The letters of a system that have values above, as `valuesAbove` says them. Found
    /// again with its state.
    var given: [ValueAbove] = []
    /// Which of the curves drawn is the line's, counting from 0, which gives
    /// it its colour; `nil` for a line that is not plotted.
    public internal(set) var plot: Int?
    /// What the slider of a line that defines a name goes between, once it
    /// has been moved or its range changed (`Slider`); `nil` until then. A
    /// line edited to say something else keeps it.
    public internal(set) var range: SliderRange?
    /// What the graph gave for a line that holds a point of it, until the
    /// line is emptied (`PointLine.swift`); `nil` for any other.
    public internal(set) var point: PointMark?
    /// An answer read from a saved worksheet, `.answered`, taken once the
    /// line asks what it answers. It is kept while the line waits for an
    /// input, and let go once the line is worked out otherwise.
    var saved: LineState?

    init(id: LineID, expression: ExpressionTree, origin: Origin?) {
        self.id = id
        self.expression = expression
        self.origin = origin
        state = .empty
    }
}

/// The identity of a line within its worksheet.
public struct LineID: Hashable, Sendable {
    public let value: Int

    public init(_ value: Int) {
        self.value = value
    }
}

/// What made a line from a badge: the operation, what it took beside the
/// selection, and the line the selection was in. The line it came from may
/// later be removed; the origin still names it, and nothing is worked out
/// from it.
public struct Origin: Hashable, Sendable {
    public let operation: OperationID
    /// One for each of the operation's parameters, as the badge gave them.
    public let arguments: [Structure]
    public let source: LineID

    public init(operation: OperationID, arguments: [Structure], source: LineID) {
        self.operation = operation
        self.arguments = arguments
        self.source = source
    }
}
