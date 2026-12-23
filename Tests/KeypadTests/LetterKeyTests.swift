import SwiftUI
import Testing

@testable import Keypad

/// A key that types a letter shows it as the caller draws a name, one that
/// types a constant as the caller draws a constant, and no other key does
/// either; every accessibility label is the key's name in the table.
@MainActor
struct LetterKeyTests {
    /// The labels the letter drawing was asked for, and as what.
    final class Asked {
        var labels: [String: KeyLetter] = [:]
    }

    /// The labels asked for when the keypad shows `layer`.
    private func asked(_ layer: GridLayer) -> [String: KeyLetter] {
        let asked = Asked()
        let view = KeypadView(
            face: KeypadFace(layer: layer),
            letter: { text, letter in
                asked.labels[text] = letter
                return Text(text)
            },
            send: { _ in })
        #expect(ImageRenderer(content: view.frame(width: 390, height: 520)).cgImage != nil)
        return asked.labels
    }

    private static func names(_ letters: String) -> [String: KeyLetter] {
        Dictionary(uniqueKeysWithValues: letters.map { (String($0), .name) })
    }

    @Test func onlyTheKeysThatTypeANameOrAConstantAreLettersAndTimesIsNotOne() throws {
        for key in KeyTable.keys {
            switch key.action {
            case .edit(.insert(.name(let name))): #expect(key.letter == .name && key.label == name.text)
            case .edit(.insert(.constant)): #expect(key.letter == .constant)
            default: #expect(key.letter == nil, "\(key.name)")
            }
        }
        let times = try #require(KeyTable.keys.first { $0.label == "×" })
        #expect(times.letter == nil)
    }

    @Test func eachLayersLettersAreDrawnByTheCallerItalicForANameAndUprightForAConstant() {
        #expect(asked(.digits) == ["x": .name, "y": .name, "π": .constant])
        #expect(asked(.letters) == Self.names("abcdefghijklmnopqrstuvwxyz"))
        #expect(asked(.capitals) == Self.names("ABCDEFGHIJKLMNOPQRSTUVWXYZ"))
        #expect(asked(.functions) == ["f": .name, "x": .name, "e": .constant, "i": .constant, "∞": .constant])
    }

    /// The letters e and i, and their capitals, are called by other names
    /// than the constants.
    @Test func noTwoKeysThatTypeDifferentThingsShareAName() {
        for key in KeyTable.keys {
            #expect(KeyTable.keys.filter { $0.name == key.name }.allSatisfy { $0.action == key.action }, "\(key.name)")
        }
    }
}
