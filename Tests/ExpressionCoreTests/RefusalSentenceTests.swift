import Testing

@testable import ExpressionCore

/// Every refusal the reading gives has its own sentence in one table, each
/// of a sentence's shape, and `(×)² − 1` is refused at its `×`.
struct RefusalSentenceTests {
    @Test func everyRefusalHasASentenceOfItsOwnOfASentencesShape() {
        let sentences = ReadingRefusal.Reason.allCases.map(\.sentence)
        #expect(Set(sentences).count == ReadingRefusal.Reason.allCases.count)
        for sentence in sentences {
            #expect(sentence.count <= 160, "\(sentence)")
            #expect(sentence.first?.isUppercase == true && sentence.hasSuffix("."), "\(sentence)")
            #expect(!sentence.contains("\n") && !sentence.contains("\"") && !sentence.contains("\\"), "\(sentence)")
        }
    }

    @Test func eachRefusalSaysWhatIsWrong() {
        let said: [ReadingRefusal.Reason: String] = [
            .emptySlot: "A box here is empty.",
            .missingOperand: "This operator has nothing on one side of it.",
            .degreeNotOnANumber: "A degree mark goes only straight after a number.",
            .moreThanOneRelation:
                "A line or a row holds one sign such as = or <, or two of <, ≤, > and ≥ that point the same way.",
            .rowWithoutARelation: "Each row of a system needs a sign such as = or <.",
            .definitionInARow: "A row of a system defines no name. Put the definition on a line above the system.",
            .systemNotWhole: "A system is a line of its own, so nothing goes beside its brace or around it.",
        ]
        for (reason, sentence) in said { #expect(reason.sentence == sentence) }
    }

    @Test func aTimesInBracketsSquaredLessOneIsRefusedAtTheTimes() throws {
        let tree = try TreeNotation.tree("@pow(@br(*);2)-1")
        do {
            _ = try tree.read()
            Issue.record("it read")
        } catch {
            #expect(error.reason == .missingOperand)
            #expect(TreeNotation.text(tree, selection: error.place) == "@pow(@br({*});2)-1")
        }
    }
}
