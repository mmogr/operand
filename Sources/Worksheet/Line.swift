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

    init(id: LineID, expression: ExpressionTree, origin: Origin?) {
        self.id = id
        self.expression = expression
        self.origin = origin
        state = .empty
    }
}

/// The identity of a line within its worksheet.
public struct LineID: Hashable, Sendable {
    // periphery:ignore - an identity is only compared, which Hashable does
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
