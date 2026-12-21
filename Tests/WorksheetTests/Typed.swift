import ExpressionCore
import Worksheet

/// Lines for the tests, each typed as the tree that writes a structure
/// spelt in its encoded form, as `["add","x",1]`.
enum Typed {
    /// The structure `expression` spells.
    static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// The tree a person would type for `expression`.
    static func tree(_ expression: String) throws -> ExpressionTree {
        try ExpressionTree(writing: try structure(expression), ids: IdentitySource())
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
    /// the end of its last section.
    func typing(_ expressions: String...) throws -> Worksheet {
        try expressions.reduce(self) { worksheet, expression in
            let section = worksheet.sections[worksheet.sections.count - 1]
            return try worksheet.applying(
                .insertLine(try Typed.tree(expression), origin: nil, section: section.id, index: section.lines.count))
        }
    }

    /// Every line, in order, through every section.
    var lines: [Line] { sections.flatMap(\.lines) }
}
