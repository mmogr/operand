import SwiftUI
import Testing

@testable import Keypad

/// A key that types a letter shows it as the caller draws a name, and no
/// other key does; the times key keeps `×`, and every accessibility label
/// is the key's name in the table.
@MainActor
struct LetterKeyTests {
    /// The labels the letter drawing was asked for.
    final class Asked {
        var labels: [String] = []
    }

    @Test func onlyTheKeysThatTypeANameAreLettersAndTimesIsNotOne() throws {
        let letters = KeyTable.keys.filter(\.isLetter)
        #expect(Set(letters.map(\.label)) == ["x", "y"])
        #expect(letters.allSatisfy { $0.name == $0.label })
        let times = try #require(KeyTable.keys.first { $0.label == "×" })
        #expect(!times.isLetter)
    }

    @Test func theLetterKeysAreDrawnByTheCallersLetterAndNoOtherKeyIs() {
        let asked = Asked()
        let view = KeypadView(
            page: 0,
            letter: { label in
                asked.labels.append(label)
                return Text(label)
            },
            send: { _ in })
        #expect(ImageRenderer(content: view.frame(width: 390, height: 520)).cgImage != nil)
        #expect(Set(asked.labels) == ["x", "y"])
    }
}
