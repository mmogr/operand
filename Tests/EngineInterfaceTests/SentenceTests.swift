import EngineInterface
import Testing

/// What is said in place of a result comes from the fixed table: every
/// sentence in it has a sentence's shape, and a key the table does not have,
/// such as an engine's message, is said as the one general sentence.
struct SentenceTests {
    @Test func everySentenceOfTheTableIsOneLineThatStartsWithACapitalAndEndsWithAFullStop() {
        let texts =
            Sentence.allCases.map(\.text)
            + EngineResult.Remark.allCases.map { $0.leads ? $0.text + " x = 0." : $0.text }
        for text in texts {
            #expect(text.count <= Sentence.maximumLength, "\(text)")
            #expect(text.first?.isUppercase == true && text.last == ".", "\(text)")
            #expect(text.unicodeScalars.allSatisfy(Self.isAllowed), "\(text)")
        }
        #expect(Set(texts).count == texts.count)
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
