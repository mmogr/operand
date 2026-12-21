import EngineInterface
import Testing

/// What is said in place of a result comes from the fixed table: every
/// sentence in it has a sentence's shape, and a key the table does not have,
/// such as an engine's message, is said as the one general sentence.
struct SentenceTests {
    @Test func everySentenceOfTheTableIsOneLineThatStartsWithACapitalAndEndsWithAFullStop() {
        for sentence in Sentence.allCases {
            let text = sentence.text
            #expect(text.count <= Sentence.maximumLength, "\(sentence)")
            #expect(text.first?.isUppercase == true && text.last == ".", "\(sentence)")
            #expect(text.unicodeScalars.allSatisfy(Self.isAllowed), "\(sentence)")
        }
        #expect(Set(Sentence.allCases.map(\.text)).count == Sentence.allCases.count)
    }

    @Test func everyKeyIsLowerCaseWordsJoinedByHyphens() {
        for sentence in Sentence.allCases {
            let words = sentence.rawValue.split(separator: "-", omittingEmptySubsequences: false)
            #expect(words.allSatisfy { !$0.isEmpty && $0.allSatisfy { ("a"..."z").contains($0) } }, "\(sentence)")
            #expect(Sentence(key: sentence.rawValue) == sentence)
        }
    }

    @Test func aKeyTheTableDoesNotHaveIsSaidAsTheGeneralSentence() {
        let messages = [
            "ValueError: math domain error.", "Traceback (most recent call last): ZeroDivisionError.",
            "AttributeError: 'Mul' object has no attribute 'is_Integer'.", "There is no solution.", "", "NO-SOLUTION",
        ]
        for message in messages {
            #expect(Sentence(key: message) == .couldNotDoThis, "\(message)")
            #expect(Sentence(key: message).text == "The engine could not do this.")
        }
    }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator, .surrogate, .privateUse, .unassigned: false
        case .spaceSeparator: scalar == " "
        default: scalar != "\"" && scalar != "\\"
        }
    }
}
