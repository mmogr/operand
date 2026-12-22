import ExpressionCore

/// One key of the keypad: what it shows, what it is called, where it sits
/// and what it does. Every key is a row of `KeyTable`, and the keypad view
/// draws that table and holds no key of its own.
public struct Key: Hashable, Sendable {
    /// What the key shows.
    public let label: String
    /// What the key is called aloud, for its accessibility label.
    public let name: String
    public let place: KeyPlace
    public let action: KeyAction
    /// Small text drawn at the label's upper and lower right, or `nil`: the
    /// definite integral's key shares its label with the integral's, and
    /// its limits tell the two apart.
    public let limits: KeyLimits?

    /// Whether the key types a letter, a name: its label is drawn as the
    /// worksheet draws a name, in the maths italic face.
    public var isLetter: Bool {
        if case .edit(.insert(.name)) = action { true } else { false }
    }
}

/// The two small marks a key draws at its label's right, one above the
/// other.
public struct KeyLimits: Hashable, Sendable {
    public let upper: String
    public let lower: String
}

/// Where a key sits: in the grid's first layer, or on a page of the
/// template row, at a row and a column counted from 0, over `width`
/// columns.
public struct KeyPlace: Hashable, Sendable {
    public enum Part: Hashable, Sendable {
        /// The fixed grid of six columns.
        case grid
        /// The template row, on this page, counted from 0.
        case templates(page: Int)
    }

    public let part: Part
    public let row: Int
    public let column: Int
    public let width: Int

    /// The columns the key covers.
    public var columns: Range<Int> { column..<column + width }
}

/// What a key does: an edit of the expression, or an action of the keypad
/// that is not an edit.
public enum KeyAction: Hashable, Sendable {
    case edit(Edit)
    case keypad(KeypadAction)
}

/// The actions of keys that are not edits of the expression.
public enum KeypadAction: Hashable, Sendable, CaseIterable {
    /// Moves the cursor to the next slot (`CursorMove.nextSlot`).
    case nextSlot
    /// Moves the cursor out past the brackets around it: the `)` key.
    case leaveBrackets
    /// Puts the last result in, as `ans`.
    case answer
    /// Works the line out: `EXE`.
    case execute
    /// Turns the template row to its next page, and from the last back to
    /// the first.
    case nextPage
    /// Starts a new section at the line the keypad edits: a divider.
    case insertDivider
}
