import ExpressionCore
import Keypad

/// The line the keypad edits, as the editor holds it: its tree, its cursor,
/// any selection and its path, the source of its nodes' identities, and what
/// the keypad shows. `Session` takes each change to its tree
/// into the worksheet line it is, which holds the result, the saved form
/// and undo.
///
/// A key's action goes to `ExpressionCore`: an edit to `applying(_:at:ids:)`,
/// or to `applying(_:over:ids:)` over the selection when there is one,
/// next-slot to `moving(_:_:)` and `)` to `leavingBrackets(_:)`. An action
/// the model refuses leaves the line as it was, and one that only turns the
/// keypad keeps the selection too, for the key it turns to. Taps select (`tap(_:)`),
/// and a suggestion for the cursor's slot is typed as its key would be
/// (`choose(_:)`).
public struct Line {
    public internal(set) var tree = ExpressionTree.empty
    public internal(set) var cursor = Cursor(slot: .root, offset: 0) {
        didSet { (nextTapPlacesCaret, showsMatrixEdits) = (false, false) }
    }
    /// Whether a tap where the caret is leaves it there and selects nothing,
    /// as no tap put it there; until the caret is next placed.
    var nextTapPlacesCaret = false
    /// Whether the edits of the matrix the cursor is in are shown, as the button
    /// at the line's end asks (`LineMatrix.swift`), until the cursor moves.
    public internal(set) var showsMatrixEdits = false
    public private(set) var face = KeypadFace()
    /// The selected run, or `nil`.
    public internal(set) var selection: Selection? {
        didSet { showsMatrixEdits = false }
    }
    /// The levels from the node first selected out to the line's own row,
    /// which the bubble beside the line shows; empty with no selection.
    public internal(set) var path: [SelectionLevel] = []
    /// What the definitions above the line give each name, as the worksheet
    /// has it (`Worksheet.Line.names`), which says how a call is selected.
    var names: [Name: NameMeaning] = [:]
    private let ids: IdentitySource

    public init() {
        ids = IdentitySource()
    }

    /// The editor of `tree`, with the cursor at `place`, or at its end when
    /// `place` is not one of its places, with the keypad showing `face`, and
    /// with `names` for what the definitions above it give each name.
    public init(
        editing tree: ExpressionTree, at place: Cursor? = nil, face: KeypadFace = KeypadFace(),
        names: [Name: NameMeaning] = [:]
    ) {
        self.tree = tree
        self.names = names
        ids = IdentitySource(after: tree)
        cursor = place.flatMap { tree.contains($0) ? $0 : nil } ?? tree.places.last ?? cursor
        self.face = face
    }

    /// Whether the keypad carries `action` out. `ans` waits for a result to
    /// recall, which no issue gives it yet; `EXE` is the session's.
    public static func carriesOut(_ action: KeyAction) -> Bool {
        action != .keypad(.answer)
    }

    /// Whether a press of the key with `action` does anything on this line as it is.
    /// The key of the brace alone has lines it does nothing on
    /// (`ExpressionTree.addingToASystem(at:ids:)`).
    func takes(_ action: KeyAction) -> Bool {
        guard case .edit(.insertSystem) = action else { return Self.carriesOut(action) }
        return (try? applying(.insertSystem)) != nil
    }

    /// What `edit` gives over the selection, or at the cursor with none.
    private func applying(_ edit: Edit) throws(TreeEditError) -> Edited {
        if let selection { return try tree.applying(edit, over: selection, ids: ids) }
        return try tree.applying(edit, at: cursor, ids: ids)
    }

    /// Takes the tree the worksheet holds for the line, which can have another
    /// sign after `f(x)` (`Change.editLine`) and has the same nodes, so the
    /// cursor stays where it is.
    mutating func take(settled: ExpressionTree) {
        if settled != tree { tree = settled }
    }

    /// Shows `tab` on the keypad, and leaves the line, its cursor and its
    /// selection as they are.
    public mutating func choose(_ tab: KeypadTab) {
        face.choose(tab)
    }

    /// The line after a key with `action` is pressed. The key acts over the
    /// selection when there is one, and leaves nothing selected.
    public mutating func press(_ action: KeyAction) {
        face.press(action)
        if action.onlyTurnsTheKeypad { return }
        let edited: Edited? = if case .edit(let edit) = action { try? applying(edit) } else { nil }
        clearSelection()
        switch action {
        case .edit:
            guard let edited else { return }
            tree = edited.tree
            cursor = edited.cursor
        case .keypad(.nextSlot): cursor = tree.moving(cursor, .nextSlot) ?? cursor
        case .keypad(.leaveBrackets): cursor = tree.leavingBrackets(cursor) ?? cursor
        case .keypad: break
        }
    }
}
