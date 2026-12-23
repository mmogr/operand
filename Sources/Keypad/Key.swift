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

/// Where a key sits: in a part of the keypad, at a row and a column counted
/// from 0 at the keypad's top left, or at the left of the row over the key that
/// offers it, over `width` columns.
public struct KeyPlace: Hashable, Sendable {
    /// The keys that show together.
    public enum Part: Hashable, Sendable {
        /// The first two rows, under a tab other than the letters'.
        case tab(KeypadTab)
        /// The three rows of digits below them, under the same tabs.
        case digits
        /// The first five rows under the letters' tab: a to z, and θ.
        case letters
        /// The same rows once shift is pressed: A to Z, and Θ.
        case capitals
        /// The last row, under every tab.
        case last
        /// What a press held on the key with this action offers, in a row over
        /// that key wherever it is (`HeldRow`), by column from the left. No row
        /// of the keypad has them.
        case held(KeyAction)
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
    /// Turns the letters to capitals for the next one typed, and back.
    case shift
    /// Starts a new section at the line the keypad edits: a divider.
    case insertDivider
    /// Starts the definition of a function on an empty line: `f(x) :=`.
    case defineFunction
}
