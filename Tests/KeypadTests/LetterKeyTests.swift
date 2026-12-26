import SwiftUI
import Testing

@testable import Keypad

/// A key that types a letter shows it as the caller draws a name, one that
/// types a constant or a function as the caller draws those, and no other key
/// is drawn so; every accessibility label is the key's name in the table.
@MainActor
struct LetterKeyTests {
    /// The labels the letter drawing was asked for, and as what.
    final class Asked {
        var labels: [String: KeyLetter] = [:]
    }

    /// The labels asked for when the keypad shows `face`.
    private func asked(_ face: KeypadFace) -> [String: KeyLetter] {
        let asked = Asked()
        let view = KeypadView(
            face: face,
            drawing: KeyDrawing(
                letter: { text, letter, growth in
                    asked.labels[text] = letter
                    #expect(growth == 1, "A letter is not as it was at the usual text size")
                    return Text(text)
                },
                nameWidth: { _ in 20 }, template: { _ in AnyView(Color.clear) }),
            send: { _ in })
        #expect(ImageRenderer(content: view.frame(width: 390, height: 520)).cgImage != nil)
        return asked.labels
    }

    private static func names(_ letters: String) -> [String: KeyLetter] {
        Dictionary(uniqueKeysWithValues: letters.map { (String($0), .name) })
    }

    @Test func onlyTheKeysThatTypeANameAConstantOrAFunctionAreLettersAndTimesIsNotOne() throws {
        for key in KeyTable.keys {
            switch key.action {
            case .edit(.insert(.name(let name))): #expect(key.letter == .name && key.label == name.text)
            case .edit(.insert(.constant)): #expect(key.letter == .constant)
            case .edit(.insertTemplate(.function(let name))):
                #expect(key.letter == .function && key.label == name.text)
            default: #expect(key.letter == nil, "\(key.name)")
            }
        }
        let times = try #require(KeyTable.keys.first { $0.label == "×" })
        #expect(times.letter == nil)
    }

    @Test func eachTabsLettersAreDrawnByTheCallerItalicForANameAndUprightForAConstant() throws {
        let digits = Self.names("xy")
        #expect(asked(KeypadFace()) == digits.merging(["π": .constant, "e": .constant]) { $1 })
        #expect(
            asked(KeypadFace(tab: .calculus))
                == digits.merging(["f": .name, "i": .constant, "∞": .constant]) { $1 })
        #expect(asked(KeypadFace(tab: .letters)) == Self.names("abcdefghijklmnopqrstuvwxyzθ"))
        #expect(asked(try #require(KeypadViewTests.faces.last)) == Self.names("ABCDEFGHIJKLMNOPQRSTUVWXYZΘ"))
        for (tab, function) in [(KeypadTab.trigonometry, "sin"), (.more, "gamma")] {
            let labels = asked(KeypadFace(tab: tab))
            #expect(labels.filter { $0.value != .function } == digits && labels[function] == .function)
        }
    }

    @Test func aSignIsSetHeavierAndADigitIsNot() {
        let signs = Set(KeyTable.keys.filter(\.isSign).map(\.label))
        #expect(signs.isSuperset(of: ["÷", "×", "−", "+", "=", ":=", "(", ")", "!", ",", "°"]))
        #expect(signs.isDisjoint(with: ["0", "7", ".", "x", "π", "sin", "ans", "⌫", "→", "EXE", "⇧"]))
    }

    /// The letters e and i, and their capitals, are called by other names
    /// than the constants.
    @Test func noTwoKeysThatTypeDifferentThingsShareAName() {
        for key in KeyTable.keys {
            #expect(KeyTable.keys.filter { $0.name == key.name }.allSatisfy { $0.action == key.action }, "\(key.name)")
        }
    }
}
