import EngineInterface
import ExpressionCore
import Worksheet

/// Lines for the tests, each typed as the tree that writes a structure
/// spelt in its encoded form, as `["add","x",1]`.
enum Typed {
    /// The structure `expression` spells.
    static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// Where a result holds, as `condition` spells it in a worksheet saved before
    /// version 10.
    static func condition(_ condition: String) throws -> EngineResult.Condition {
        try EngineResult.Condition.decode(in: Array(condition.utf8), at: 0, .before).condition
    }

    /// The tree a person would type for `expression`.
    static func tree(_ expression: String) throws -> ExpressionTree {
        try ExpressionTree(writing: try structure(expression), ids: IdentitySource())
    }

    /// The tree of `system` with what its first row holds taken out.
    static func withABlankRow(_ system: String) throws -> ExpressionTree {
        let tree = try tree(system)
        guard let (node, rows) = tree.root.system else { return tree }
        let blank = SystemRows([Slot()] + rows.rows.dropFirst())!
        return try ExpressionTree(root: Slot([Node(id: node.id, kind: .system(blank))]))
    }

    /// A line part way through being typed: `1 +`.
    static func unfinished() throws -> ExpressionTree {
        try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .digit(Digit(1)!)), Node(id: NodeID(2), kind: .plus)]))
    }

    /// The number `expression` works out to.
    static func number(_ expression: String) throws -> Fraction {
        try structure(expression).exactValue()
    }
}

extension Worksheet {
    /// The worksheet with a line typed for each expression, in order, at
    /// the end of its last section, once the native arithmetic has worked
    /// out what it can.
    func typing(_ expressions: String...) async throws -> Worksheet {
        let typed = try expressions.reduce(self) { worksheet, expression in
            let section = worksheet.sections[worksheet.sections.count - 1]
            return try worksheet.applying(
                .insertLine(try Typed.tree(expression), origin: nil, section: section.id, index: section.lines.count))
        }
        return await typed.settled
    }

    /// The worksheet after `change`, once the native arithmetic has worked
    /// out what it can.
    func changing(_ change: Change) async throws -> Worksheet {
        await (try applying(change)).settled
    }

    /// Every line, in order, through every section.
    var lines: [Line] { sections.flatMap(\.lines) }
}
