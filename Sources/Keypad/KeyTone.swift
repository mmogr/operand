import SwiftUI

/// How light a key is, by what it does: the digits stand out from the keys
/// that type the rest, and the keys that type nothing stand back.
enum KeyTone: Hashable, CaseIterable {
    /// The digits and the point.
    case digit
    /// What else types: an operator, a name, a constant, a function, a
    /// template or the last answer.
    case typing
    /// What types nothing: it turns the keypad, moves the caret or takes back
    /// what was typed.
    case turning
    /// `EXE`, the one key in the accent.
    case execute

    init(_ action: KeyAction) {
        switch action {
        case .edit(.insert(.digit)), .edit(.insert(.decimalPoint)): self = .digit
        case .edit(.backspace): self = .turning
        case .edit: self = .typing
        case .keypad(let action):
            switch action {
            case .execute: self = .execute
            // It moves the caret, but is the other of the pair with `(`.
            case .leaveBrackets: self = .typing
            case .answer, .insertDivider, .defineFunction: self = .typing
            case .nextSlot, .shift: self = .turning
            }
        }
    }

    /// The key's own colour, over `KeypadView.graphite`.
    var ground: Color {
        switch self {
        case .digit: Color(red: 0x39 / 255, green: 0x3F / 255, blue: 0x4C / 255)
        case .typing: Color(red: 0x28 / 255, green: 0x2C / 255, blue: 0x35 / 255)
        case .turning: Color(red: 0x1C / 255, green: 0x1F / 255, blue: 0x26 / 255)
        case .execute: KeypadView.amber
        }
    }

    /// The colour of what is written on it.
    var ink: Color { self == .execute ? KeypadView.graphite : .white }

    /// Its edge with Increase Contrast, which parts it from the ground as its own
    /// colour does not. `EXE` needs none.
    var edge: Color { self == .execute ? .clear : .white.opacity(0.35) }

    /// How much of its own colour a key has while it is pressed: about as little
    /// as what is written on `EXE` can be read on.
    static let pressed = 0.62

    /// How strong a key that is dimmed is.
    static func dimmed(isStrong: Bool) -> Double { isStrong ? 0.6 : 0.35 }
}
