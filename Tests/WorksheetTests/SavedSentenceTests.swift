import EngineInterface
import Testing

@testable import Worksheet

/// Why a line has no answer is saved by the sentence's key, so a worksheet saved
/// before a sentence was reworded says it in the words of today.
struct SavedSentenceTests {
    @Test func aSentenceIsSavedByItsKeyAndOpensInTheWordsOfToday() async throws {
        let undone = #"["integral",["sin",["sin","x"]],"x",0,1]"#
        let typed = try await Worksheet().typing(undone)
        let request = try WorksheetModelTests.simplify(undone)
        let answered = typed.answering(typed.lines[0].id, request, with: .failed(.noAntiderivative))
        let saved = SavedExample.text(try answered.saved())
        #expect(saved.contains(#""failed":"no-antiderivative""#) && !saved.contains("was found"))
        let read = try Worksheet(saved: SavedExample.bytes(saved))
        #expect(read.asking.isEmpty)
        #expect(read.lines[0].state.sentence == "No exact value was found. Try it as a decimal.")
    }

    @Test func everySentenceKeepsTheKeyItWasSavedBy() {
        #expect(
            Sentence.allCases.map(\.rawValue) == [
                "could-not-do-this", "too-large", "arguments-do-not-fit", "engine-did-not-load", "engine-busy",
                "no-solution", "no-real-solution", "every-number", "cannot-solve", "no-end-of-solutions",
                "no-antiderivative", "check-failed", "not-defined", "not-finite", "limit-does-not-exist",
                "does-not-converge", "no-inverse", "not-rational", "no-series", "not-square", "shapes-do-not-fit",
                "cannot-be-sampled", "cannot-be-marked",
            ])
    }
}
