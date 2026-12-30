/// An expression as a person builds it: a tree of nodes in slots.
///
/// The tree holds what was typed and nothing worked out from it. A slot is a
/// row of nodes; a digit, a decimal point, a name and each operator is a
/// node of its own in that row, and a template, such as a fraction, is a
/// node whose slots hold rows in turn. Which digits make one number, where a
/// multiplication is implied, whether a minus negates or subtracts, and what
/// an `=` or a `:=` joins are a reading of the row, not part of the tree:
/// `read()` gives them, by the rules of `ReadingRule`. A row like `1 +`, part way
/// through being typed, is a tree like any other. So an operator is one node
/// whatever it joins, and each node in a row is one thing that was typed.
/// One sign is held by what it means and not by its key: `=` typed after
/// `f(x)` is `defines` where the worksheet settled that it defines f
/// (`Worksheet/DefiningSign.swift`).
///
/// The top of the tree is itself a slot, so an empty line is an empty slot.
/// `docs/adr/0008-an-expression-is-held-as-it-was-typed.md` records why
/// the tree holds rows, and the structured shape that is read from them.
///
/// Every tree a public function returns is well formed: building one, an
/// edit, and reading one back each refuse what `malformation` would find.
public struct ExpressionTree: Hashable, Sendable {
    /// The line's own slot.
    public private(set) var root: Slot

    /// The tree whose line holds `root`, or a refusal if it is not well
    /// formed.
    public init(root: Slot) throws(Malformation) {
        self.root = root
        if let malformation { throw malformation }
    }

    /// The tree whose line holds `root`, unchecked: for code that checks
    /// the result itself.
    init(unchecked root: Slot) {
        self.root = root
    }
}
