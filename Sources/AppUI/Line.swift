import ExpressionCore
import Keypad

/// One line of maths as it is typed: its tree, its cursor, the source of
/// its nodes' identities, and the page the template row shows. It is the
/// app's first composition, kept small so the editor and the keypad can be
/// tried together: one line, with no result, nothing saved and no undo. The
/// worksheet replaces it.
///
/// A key's action goes to `ExpressionCore`: an edit to `applying(_:at:ids:)`,
/// next-slot to `moving(_:_:)` and `)` to `leavingBrackets(_:)`. An action
/// the model refuses leaves the line as it was.
public struct Line {
    public private(set) var tree = ExpressionTree.empty
    public private(set) var cursor = Cursor(slot: .root, offset: 0)
    public private(set) var page = 0
    private let ids = IdentitySource()

    public init() {}

    /// Whether the line carries `action` out. `ans` and `EXE` wait for the
    /// worksheet, which gives a line a result to recall and to work out;
    /// no issue for it is filed yet.
    public static func carriesOut(_ action: KeyAction) -> Bool {
        action != .keypad(.answer) && action != .keypad(.execute)
    }

    /// The line after a key with `action` is pressed.
    public mutating func press(_ action: KeyAction) {
        switch action {
        case .edit(let edit):
            guard let edited = try? tree.applying(edit, at: cursor, ids: ids) else { return }
            tree = edited.tree
            cursor = edited.cursor
        case .keypad(.nextSlot): cursor = tree.moving(cursor, .nextSlot) ?? cursor
        case .keypad(.leaveBrackets): cursor = tree.leavingBrackets(cursor) ?? cursor
        case .keypad(.nextPage): page = (page + 1) % KeyTable.pageCount
        case .keypad(.answer), .keypad(.execute): break
        }
    }

    /// Puts the cursor at `place`, as a tap does, if it is a place in the
    /// line.
    public mutating func move(to place: Cursor) {
        if tree.contains(place) { cursor = place }
    }
}
