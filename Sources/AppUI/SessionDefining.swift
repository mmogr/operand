import ExpressionCore
import Keypad
import Worksheet

/// The key that starts the definition of a function, `f(x) =`. It types a
/// whole line's start, so it is for an empty line of the worksheet alone,
/// and it takes the first of f, g and h that the section does not define.
extension Session {
    /// The function the key defines, or `nil` where it does nothing.
    var functionToDefine: Name? {
        guard replacing == nil, editor.tree.root.nodes.isEmpty else { return nil }
        return history.present.functionToDefine(at: editing)
    }

    /// Whether a press of the key with `action` does anything.
    func carriesOut(_ action: KeyAction) -> Bool {
        action == .keypad(.defineFunction) ? functionToDefine != nil : Line.carriesOut(action)
    }
}

extension Line {
    /// Types `name(x)` and the sign that defines, each part as its own key does,
    /// with the caret after it.
    mutating func define(_ name: Name) {
        guard let parameter = Name("x") else { return }
        for action: KeyAction in [
            .edit(.insert(.name(name))), .edit(.insertTemplate(.brackets)), .edit(.insert(.name(parameter))),
            .keypad(.leaveBrackets), .edit(.insert(.defines)),
        ] {
            press(action)
        }
    }
}
