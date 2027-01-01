import ExpressionCore
import Operations

/// An expression being filled in to go in place of a name, for the badge of
/// an operation that takes one, as "Substitute for x": the badge, and the
/// selection and the line it acts on. It is held beside the worksheet and is
/// no part of it, so nothing changes until the operation is run with the
/// expression (`Worksheet.operating(_:replacement:on:in:)`).
public struct Replacement: Hashable, Sendable {
    public let offer: Offer
    public let selection: Selection
    public let source: LineID
    /// The name the expression goes in place of, and an equals sign, `x =`,
    /// drawn before the slot that is filled.
    public let head: ExpressionTree

    /// `nil` for a badge that asks for no replacement.
    public init?(_ offer: Offer, on selection: Selection, in source: LineID) {
        guard let name = offer.replacing,
            let head = try? ExpressionTree(
                root: Slot([Node(id: NodeID(1), kind: .name(name)), Node(id: NodeID(2), kind: .equals)]))
        else { return nil }
        self.offer = offer
        self.selection = selection
        self.source = source
        self.head = head
    }

    /// What `tree` puts in place of the name, `nil` when it is empty, or why
    /// it cannot go there: it does not read, or it is not an expression.
    /// `names` is what the line acted on is read with (`Line.names`).
    public static func read(
        _ tree: ExpressionTree, with names: [Name: NameMeaning] = [:]
    ) throws(LineError) -> Structure? {
        guard !tree.root.nodes.isEmpty else { return nil }
        let structure: Structure
        do {
            structure = try tree.read(with: names)
        } catch {
            throw .unreadable(error)
        }
        switch structure {
        case _ where structure.isInequality: throw .notAnExpression
        case .matrix, .operation(.equation, _), .operation(.define, _), .operation(.list, _), .operation(.tuple, _),
            .operation(.system, _):
            throw .notAnExpression
        default: return structure
        }
    }
}

extension Origin {
    /// The names the operation takes as its variable.
    var variables: [Name] {
        taken.compactMap { parameter, argument in
            if parameter == .variable, case .name(let name) = argument { name } else { nil }
        }
    }

    /// The place among the arguments of the expression the operation puts
    /// in place of its variable, if it takes one.
    var replacementIndex: Int? {
        taken.firstIndex { $0.0 == .replacement }
    }

    /// What was put in place of what, as the equation `x = 2`, for an
    /// operation that does so, as its name alone does not say it. It is not
    /// a definition, `x := 2`, as the lines below the line do not see it. It is as it
    /// was typed.
    public var replacement: ExpressionTree? {
        guard let index = replacementIndex, let name = variables.first else { return nil }
        return try? ExpressionTree(
            writing: .operation(.equation, [.name(name), arguments[index]]), ids: IdentitySource())
    }

    private var taken: [(Operation.Parameter, Structure)] {
        let row = OperationTable.operations.first { $0.id == operation }
        return Array(zip(row?.parameters ?? [], arguments))
    }
}
