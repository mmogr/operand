import ExpressionCore
import SwiftUI

/// How the worksheet draws what a key types. The keypad knows what that is and
/// not how it is drawn, so its caller gives this.
public struct KeyDrawing {
    /// A letter, a constant or a function's name.
    let letter: (String, KeyLetter) -> Text
    /// A template with its slots empty, as large as the key has room for.
    let template: (ExpressionTree) -> AnyView

    public init(letter: @escaping (String, KeyLetter) -> Text, template: @escaping (ExpressionTree) -> AnyView) {
        self.letter = letter
        self.template = template
    }
}

extension Key {
    /// Whether the label is a sign in the system's font, an operator, a mark or
    /// a bracket: its strokes are thinner than a digit's, so it is set heavier.
    var isSign: Bool {
        switch action {
        case .edit(.insert(.digit)), .edit(.insert(.decimalPoint)), .edit(.backspace): false
        case .edit: letter == nil
        case .keypad(let action): action == .leaveBrackets
        }
    }

    /// What the key types on an empty line, if it is a template that is drawn
    /// as it is there: a power after `KeyTable.operand`, as its key takes what
    /// is before it. It is `nil` for a function, whose key has its name, and
    /// for brackets, whose key is `(` beside the key that closes them.
    var template: ExpressionTree? {
        let ids = IdentitySource()
        switch action {
        case .edit(.insertTemplate(.function)), .edit(.insertTemplate(.brackets)): return nil
        case .edit(.insertTemplateOverOperand(let template)):
            guard
                let typed = try? ExpressionTree.empty.applying(
                    KeyTable.operand, at: Cursor(slot: .root, offset: 0), ids: ids)
            else {
                return nil
            }
            return try? typed.tree.applying(.insertTemplateOverOperand(template), at: typed.cursor, ids: ids).tree
        case .edit(let edit):
            switch edit {
            case .insertTemplate, .insertPowerOfE:
                return try? ExpressionTree.empty.applying(edit, at: Cursor(slot: .root, offset: 0), ids: ids).tree
            default: return nil
            }
        case .keypad: return nil
        }
    }
}
