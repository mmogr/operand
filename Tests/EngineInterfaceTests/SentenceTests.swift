import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// What is said in place of a result comes from the fixed table: every
/// sentence in it has a sentence's shape, and a key the table does not have,
/// such as an engine's message, is said as the one general sentence.
struct SentenceTests {
    @Test func everySentenceOfTheTableIsOneLineThatStartsWithACapitalAndEndsWithAFullStop() throws {
        let letter = try #require(Name("n"))
        let remarks = RemarkCases.all.map { $0.text(wholeNumber: letter) + ($0.leads ? " x = 0." : "") }
        #expect(Set(remarks).count == remarks.count)
        // A remark may be several sentences, each no longer than one of the table may be.
        let said = remarks.flatMap { $0.replacing(". ", with: ".\n").split(separator: "\n").map(String.init) }
        for text in Sentence.allCases.map(\.text) + said {
            #expect(text.count <= Sentence.maximumLength, "\(text)")
            #expect(text.first?.isUppercase == true && text.last == ".", "\(text)")
            #expect(text.unicodeScalars.allSatisfy(Self.isAllowed), "\(text)")
        }
        #expect(Set(Sentence.allCases.map(\.text)).count == Sentence.allCases.count)
    }

    /// The first 11 are all that were said before a remark was a set of kinds,
    /// and read as they did.
    @Test func aRemarkIsASentenceForEachOfItsKindsAndOneForTheValuesThatAreNoSolutions() throws {
        let letter = try #require(Name("n"))
        let texts: [(EngineResult.Remark, String)] = [
            ([.realSolutionsOnly], "Only the real solutions are listed. There may be complex ones."),
            ([.everyNumberExcept], "Every number except"),
            ([.anyWholeNumber], "Here n is any whole number."),
            (
                [.anyWholeNumber, .realSolutionsOnly],
                "Here n is any whole number. Only the real solutions are listed. There may be complex ones."
            ),
            ([.anyWholeNumberButZero], "Here n is any whole number except 0."),
            (
                [.anyWholeNumberButZero, .realSolutionsOnly],
                "Here n is any whole number except 0. Only the real solutions are listed. There may be complex ones."
            ),
            ([.notWhereItDividesByZero], "A value that makes the equation divide by 0 is not a solution."),
            ([.notWhereARootIsNegative], "A value that needs a square root to be negative is not a solution."),
            (
                [.notWhereItDividesByZero, .notWhereARootIsNegative],
                "A value that makes the equation divide by 0, or needs a square root to be negative, is not a solution."
            ),
            ([.othersLeftOut], "There are other solutions, which are not listed."),
            (
                [.othersLeftOut, .notWhereItDividesByZero],
                "There are other solutions, which are not listed. "
                    + "A value that makes the equation divide by 0 is not a solution."
            ),
            (
                [.realSolutionsOnly, .notWhereARootIsNegative],
                "Only the real solutions are listed. There may be complex ones. "
                    + "A value that needs a square root to be negative is not a solution."
            ),
            (
                [
                    .notWhereARootIsNegative, .notWhereItDividesByZero, .othersLeftOut, .realSolutionsOnly,
                    .anyWholeNumber,
                ],
                "Here n is any whole number. Only the real solutions are listed. There may be complex ones. "
                    + "There are other solutions, which are not listed. A value that makes the equation divide by 0, "
                    + "or needs a square root to be negative, is not a solution."
            ),
            ([], ""),
        ]
        for (remark, text) in texts { #expect(remark.text(wholeNumber: letter) == text) }
    }

    @Test func kindsThatContradictOneAnotherMakeNoRemark() {
        #expect(EngineResult.Remark([.anyWholeNumber, .anyWholeNumberButZero, .realSolutionsOnly]) == nil)
        for kind in EngineResult.Remark.Kind.allCases where kind != .everyNumberExcept {
            #expect(EngineResult.Remark([.everyNumberExcept, kind]) == nil, "\(kind)")
        }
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
