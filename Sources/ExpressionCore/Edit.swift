/// What a key asks of the tree, applied at a cursor or over a selection by
/// `ExpressionTree.applying(_:at:ids:)` and `applying(_:over:ids:)`.
///
/// | Key | At a cursor | Over a selection |
/// | --- | --- | --- |
/// | An atom | inserted; cursor past it | replaces the run; cursor past it |
/// | A template | inserted empty; cursor in its first slot | holds the run; cursor in its first empty slot |
/// | A template over the operand | holds the operand before the cursor, as over a run | as a template |
/// | The power of e | inserted; cursor in its empty exponent | holds the run as its exponent; cursor past it |
/// | A call | inserted, its argument in brackets; cursor past it | holds the run in its brackets; cursor past it |
/// | A system | put in, or given a row, as `addingToASystem(at:ids:)` says | as at the start of the run |
/// | A limit's side | its sign raised over the operand before the cursor | raised over the run; cursor past it |
/// | Backspace | removes an atom or an empty template, else steps in, as below | removes the run; the slot stays |
///
/// An atom is a digit, `.`, a name, a constant, an operator, `!` or `,`. A
/// template over a run holds it in the slot its kind names for a selection
/// (`NodeKind.slotForSelection`); when no slot is left empty, the cursor
/// goes past the template. The operand before a cursor is the run
/// `ExpressionTree.operand(before:)` gives, and when it is empty the
/// template is inserted empty, as at a cursor.
///
/// Backspace at a cursor:
///
/// - after an atom, or a template whose every slot is empty, removes it;
/// - after a template that holds anything, moves the cursor to the end of
///   its last slot in reading order and changes nothing, so one key never
///   loses what a template holds: backspace goes on to remove it from the
///   right, slot by slot;
/// - at the start of a template's first slot, removes the template and
///   puts what its slots held, in reading order, where it was, with the
///   cursor before them, and a slot the template left out gives nothing.
///   The rows join, so the meaning can change: a fraction of 1 over 2
///   becomes the number `12`, a root of index 3 over x becomes `3x`, and a
///   definite integral becomes a run of its parts. ADR 0008 records this as
///   a cost of the model. A matrix is not unwrapped: one that holds
///   anything is stepped out of, the cursor going to just before it and
///   nothing removed, so one key never loses its grid; an empty one goes.
///   A system holding anything is left so too;
/// - in a blank row of a system, takes the row away, and the cursor goes to the
///   end of the row above. A blank first row has none above it, so the cursor
///   goes to the start of the one that takes its place: what is typed next is
///   still in the first row. A system has two rows at least, so with two left it
///   goes itself, and what the other row holds stays in the line, with the cursor
///   at its end, or at its start where the first row was the blank one;
/// - at the start of any later slot, moves the cursor to the end of the
///   slot before it and changes nothing;
/// - at the start of the line, does nothing, and says so in `effect`.
///
/// Over a selection, backspace removes the run and leaves its slot, empty
/// if the run was all of it: a slot a template must have is never removed.
/// A run that is a term of a sum, as `ExpressionTree.path(from:)` names
/// it, goes with the operator joining it to the term before it, or for a
/// first term with the `+` after it, so `2x − 3y = 8` less `3y` is
/// `2x = 8`; a `−` after a first term stays as the next term's sign, so
/// `3 − x` less `3` is `−x`, and `x − −3` less `x` is `3`.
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
    /// Inserts a power whose base is the constant e, or makes the selection
    /// the exponent of one.
    case insertPowerOfE
    /// Inserts the first name and, in brackets after it, the second, as `f(x)`,
    /// or puts the name before the selection and the selection in the brackets.
    /// The nodes are those the name's key and the brackets' make.
    case insertCall(Name, argument: Name)
    /// Puts in a system, on an empty line or around the one relation a line is, or
    /// adds a row below the cursor's in one.
    case insertSystem
    /// Raises the − or + that names a limit's side (`LimitSide`) over the
    /// operand before the cursor, or the selection.
    case nameSide(LimitSide)
    /// Removes what is before the cursor, or the selection.
    case backspace
}

/// The tree an edit gives, and the cursor after it, which is a place in that
/// tree.
public struct Edited: Hashable, Sendable {
    public let tree: ExpressionTree
    public let cursor: Cursor
    public let effect: EditEffect

    init(tree: ExpressionTree, cursor: Cursor, effect: EditEffect = .changed) {
        self.tree = tree
        self.cursor = cursor
        self.effect = effect
    }
}

/// What an edit did.
public enum EditEffect: Hashable, Sendable {
    /// The tree changed.
    case changed
    /// Only the cursor moved, as backspace does after a template that holds
    /// anything, and at the start of a slot that is not a template's first.
    case moved
    /// Nothing: backspace at the start of the line has nothing before it.
    case nothingBefore
}
