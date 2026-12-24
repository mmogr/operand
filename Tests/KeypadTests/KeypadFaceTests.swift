import ExpressionCore
import Testing

@testable import Keypad

/// What the keypad shows after a tab is chosen or a key is pressed: the tab
/// stays, and capitals last for one letter.
struct KeypadFaceTests {
    private static let letter = KeyAction.edit(.insert(.name(Name("A")!)))

    /// The face on the letters after `actions`.
    private static func letters(_ actions: [KeyAction]) -> KeypadFace {
        var face = KeypadFace(tab: .letters)
        for action in actions { face.press(action) }
        return face
    }

    @Test func theKeypadOpensOnBasicAndTheTabStaysWhateverIsPressed() {
        #expect(KeypadFace().tab == .basic)
        for tab in KeypadTab.allCases {
            var face = KeypadFace()
            face.choose(tab)
            for key in KeyTable.keys {
                face.press(key.action)
                #expect(face.tab == tab, "\(key.name)")
            }
        }
    }

    @Test func shiftHoldsForOneLetter() {
        #expect(!Self.letters([]).isShifted)
        #expect(Self.letters([.keypad(.shift)]).isShifted)
        #expect(Self.letters([.keypad(.shift), .edit(.backspace)]).isShifted)
        #expect(!Self.letters([.keypad(.shift), Self.letter]).isShifted)
        #expect(!Self.letters([.keypad(.shift), .keypad(.shift)]).isShifted)
        var chosen = Self.letters([.keypad(.shift)])
        chosen.choose(.letters)
        #expect(!chosen.isShifted)
    }
}
