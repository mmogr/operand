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

    /// How the worksheet draws what the key types, if it is a letter, the sign
    /// of a constant or a function's name, or `nil` for any other key: the
    /// label is drawn so too, which tells the letter e from the constant.
    public var letter: KeyLetter? {
        switch action {
        case .edit(.insert(.name)): .name
        case .edit(.insert(.constant)): .constant
        case .edit(.insertTemplate(.function)): .function
        default: nil
        }
    }
}

/// What is drawn in the worksheet's maths font, and how.
public enum KeyLetter: Hashable, Sendable {
    /// A name, in the maths italic face.
    case name
    /// A constant, upright.
    case constant
    /// A function's name, upright.
    case function
}

/// A part of a label that is drawn in more than one way, and the letter it
/// is, if it is one.
struct KeyLabelPart: Hashable {
    let text: String
    let letter: KeyLetter?
}

/// The two small marks a key draws at its label's right, one above the
/// other.
public struct KeyLimits: Hashable, Sendable {
    public let upper: String
    public let lower: String
}

/// Where a key sits: in a layer of the grid, or in the template row, at a
/// row and a column counted from 0, over `width` columns.
public struct KeyPlace: Hashable, Sendable {
    public enum Part: Hashable, Sendable {
        /// The grid of six columns, while it shows this layer.
        case grid(GridLayer)
        /// The template row, on this page, counted from 0.
        case templates(page: Int)
        /// The template row on every page, while the grid shows this layer:
        /// the place of the keys that turn the grid.
        case besideTemplates(GridLayer)
    }

    public let part: Part
    public let row: Int
    public let column: Int
    public let width: Int

    /// The columns the key covers.
    public var columns: Range<Int> { column..<column + width }
}

/// What the grid shows.
public enum GridLayer: Hashable, Sendable, CaseIterable {
    /// The digits, the operations and the commonest signs.
    case digits
    /// The letters a to z.
    case letters
    /// The letters A to Z.
    case capitals
    /// The functions, the constants e, i and ∞, `!`, the comma and the key
    /// for a definition of a function.
    case functions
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
    /// Turns the grid to its digits.
    case digits
    /// Turns the grid to its letters.
    case letters
    /// Turns the grid to its functions.
    case functions
    /// Turns the letters to capitals for the next one typed, and back.
    case shift
    /// Starts a new section at the line the keypad edits: a divider.
    case insertDivider
    /// Starts the definition of a function on an empty line: `f(x) :=`.
    case defineFunction
}
