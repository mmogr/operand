import ExpressionCore
import Operations

/// What the engine is asked: an operation of the table, the structure it
/// acts on, which is a selection's meaning, and the arguments beside it.
/// `EngineQueue` gives the engine only a request with one argument for each
/// of its operation's parameters in `OperationTable`.
public struct EngineRequest: Hashable, Sendable {
    public let operation: OperationID
    public let expression: Structure
    public let arguments: [Structure]

    public init(operation: OperationID, expression: Structure, arguments: [Structure]) {
        self.operation = operation
        self.expression = expression
        self.arguments = arguments
    }

    /// Whether it has one argument for each of its operation's parameters.
    var fitsItsOperation: Bool {
        arguments.count == OperationTable.operations.first { $0.id == operation }?.parameters.count
    }

    /// Whether the expression and each argument are within the bounds of
    /// the encoded form: its depth, its count of nodes and its count of
    /// bytes.
    var isWithinBounds: Bool {
        ([expression] + arguments).allSatisfy { structure in
            guard let bytes = try? structure.encoded() else { return false }
            return bytes.count <= Structure.maximumEncodedBytes
        }
    }
}

/// What a request is made for, such as a line of the worksheet. A newer
/// request for the same owner supersedes an older one.
public struct RequestOwner: Hashable, Sendable {
    // periphery:ignore - an owner is only compared, which Hashable does
    let value: Int

    public init(_ value: Int) {
        self.value = value
    }
}
