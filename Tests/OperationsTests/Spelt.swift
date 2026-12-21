import ExpressionCore

/// Structures and selections for the tests, spelt in the encoded form, as
/// `["add","x",1]`.
enum Spelt {
    /// The structure `expression` spells.
    static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// The levels from the first node of the line that writes `expression`
    /// to the whole line.
    static func path(_ expression: String) throws -> [SelectionLevel] {
        let tree = try ExpressionTree(writing: try structure(expression), ids: IdentitySource())
        return tree.path(from: Selection(slot: .root, range: 0..<1))
    }

    /// The level of the whole line that writes `structure`.
    static func line(_ structure: Structure) throws -> SelectionLevel? {
        let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
        return tree.path(from: Selection(slot: .root, range: 0..<tree.root.nodes.count)).last
    }

    /// The level of the whole line that writes `expression`.
    static func line(_ expression: String) throws -> SelectionLevel? {
        try line(try structure(expression))
    }
}
