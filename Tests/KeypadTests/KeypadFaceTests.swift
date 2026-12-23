import ExpressionCore
import Testing

@testable import Keypad

/// What a press turns the keypad to: the letters stay, capitals last for one
/// letter, and the functions go back to the digits once one is typed.
struct KeypadFaceTests {
    private static let letter = KeyAction.edit(.insert(.name(Name("A")!)))
    private static let sine = KeyAction.edit(.insertTemplate(.function(Name("sin")!)))

    /// The layer after `actions`, from the digits.
    private static func layer(_ actions: [KeyAction]) -> GridLayer {
        var face = KeypadFace()
        for action in actions { face.press(action) }
        return face.layer
    }

    @Test func theLettersStayAndTheDigitsKeyTurnsBack() {
        #expect(Self.layer([.keypad(.letters), Self.letter, Self.letter, .edit(.backspace)]) == .letters)
        #expect(Self.layer([.keypad(.letters), Self.letter, .keypad(.execute), .keypad(.nextSlot)]) == .letters)
        #expect(Self.layer([.keypad(.letters), .keypad(.digits)]) == .digits)
        #expect(Self.layer([Self.letter]) == .digits)
    }

    @Test func shiftHoldsForOneLetter() {
        #expect(Self.layer([.keypad(.letters), .keypad(.shift)]) == .capitals)
        #expect(Self.layer([.keypad(.letters), .keypad(.shift), .edit(.backspace)]) == .capitals)
        #expect(Self.layer([.keypad(.letters), .keypad(.shift), Self.letter]) == .letters)
        #expect(Self.layer([.keypad(.letters), .keypad(.shift), .keypad(.shift)]) == .letters)
        #expect(Self.layer([.keypad(.letters), .keypad(.shift), .keypad(.digits)]) == .digits)
    }

    @Test func theFunctionsGoBackToTheDigitsOnceAnythingIsInserted() {
        let inserts = [
            Self.sine, .keypad(.defineFunction), .edit(.insert(.constant(.euler))), .edit(.insert(.factorial)),
            .edit(.insert(.comma)),
        ]
        for insert in inserts { #expect(Self.layer([.keypad(.functions), insert]) == .digits) }
        #expect(Self.layer([.keypad(.functions), .edit(.backspace), .keypad(.nextSlot)]) == .functions)
        #expect(Self.layer([.keypad(.functions), .keypad(.letters)]) == .letters)
    }

    @Test func thePagesKeyTurnsThePageAndLeavesTheLayer() {
        var face = KeypadFace(page: KeyTable.pageCount - 1, layer: .letters)
        face.press(.keypad(.nextPage))
        #expect(face == KeypadFace(page: 0, layer: .letters))
    }
}
