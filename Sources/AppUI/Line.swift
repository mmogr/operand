import ExpressionCore
import Keypad

/// One line of maths as it is typed: its tree, its cursor, the source of
/// its nodes' identities, and the page the template row shows. It is the
/// app's first composition, kept small so the editor and the keypad can be
/// tried together: one line, with no result, nothing saved and no undo. The
/// worksheet replaces it.
///
/// A key's action goes to `ExpressionCore`: an edit to `applying(_:at:ids:)`,
/// or to `applying(_:over:ids:)` over the selection when there is one,
/// next-slot to `moving(_:_:)` and `)` to `leavingBrackets(_:)`. An action
/// the model refuses leaves the line as it was. Taps select (`tap(_:)`),
/// and a suggestion for the cursor's slot is typed as its key would be
/// (`choose(_:)`).
public struct Line {
    public private(set) var tree = ExpressionTree.empty
    public internal(set) var cursor = Cursor(slot: .root, offset: 0)
    public private(set) var page = 0
    /// The selected run, or `nil`.
    public internal(set) var selection: Selection?
    /// The levels from the node first selected out to the line's own row,
    /// which the context row shows as chips; empty with no selection.
    public internal(set) var path: [SelectionLevel] = []
    private let ids = IdentitySource()

    public init() {}

    /// Whether the line carries `action` out. `ans` and `EXE` wait for the
    /// worksheet, which gives a line a result to recall and to work out;
    /// no issue for it is filed yet.
    public static func carriesOut(_ action: KeyAction) -> Bool {
        action != .keypad(.answer) && action != .keypad(.execute)
    }

    /// The line after a key with `action` is pressed. The key acts over the
    /// selection when there is one, and leaves nothing selected.
    public mutating func press(_ action: KeyAction) {
        let selected = selection
        clearSelection()
        switch action {
        case .edit(let edit):
            let edited =
                if let selected { try? tree.applying(edit, over: selected, ids: ids) } else {
                    try? tree.applying(edit, at: cursor, ids: ids)
                }
            guard let edited else { return }
            tree = edited.tree
            cursor = edited.cursor
        case .keypad(.nextSlot): cursor = tree.moving(cursor, .nextSlot) ?? cursor
        case .keypad(.leaveBrackets): cursor = tree.leavingBrackets(cursor) ?? cursor
        case .keypad(.nextPage): page = (page + 1) % KeyTable.pageCount
        case .keypad(.answer), .keypad(.execute): break
        }
    }
}
