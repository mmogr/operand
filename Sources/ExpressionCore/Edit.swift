/// What a key asks of the tree, applied at a cursor or over a selection by
/// `ExpressionTree.applying(_:at:ids:)` and `applying(_:over:ids:)`.
///
/// | Key | At a cursor | Over a selection |
/// | --- | --- | --- |
/// | An atom | inserted; cursor past it | replaces the run; cursor past it |
/// | A template | inserted empty; cursor in its first slot | holds the run; cursor in its first empty slot |
/// | A template over the operand | holds the operand before the cursor, as over a run | as a template |
///
/// An atom is a digit, `.`, a name, a constant, an operator, `!` or `,`. A
/// template over a run holds it in the slot its kind names for a selection
/// (`NodeKind.slotForSelection`); when no slot is left empty, the cursor
/// goes past the template. The operand before a cursor is the run
/// `ExpressionTree.operand(before:)` gives, and when it is empty the
/// template is inserted empty, as at a cursor.
///
/// Every key inserts what it says wherever the cursor is, since the tree
/// holds what was typed and reading a row decides what it means: a digit
/// after a name, a second decimal point in a run of digits, an operator at
/// the start of a row and a template between two digits are all inserted
/// as they are. An empty selection acts as a cursor at its place. A slot a
/// kind may leave out is present or absent by the `Template` chosen, and
/// stops existing only with its template.
public enum Edit: Hashable, Sendable {
    /// Inserts an atom.
    case insert(Atom)
    /// Inserts a template, or wraps the selection in one.
    case insertTemplate(Template)
    /// Inserts a template holding the operand before the cursor, as the
    /// power key does, or wraps the selection in one.
    case insertTemplateOverOperand(Template)
}

/// The tree an edit gives, and the cursor after it, which is a place in that
/// tree.
public struct Edited: Hashable, Sendable {
    public let tree: ExpressionTree
    public let cursor: Cursor
}
