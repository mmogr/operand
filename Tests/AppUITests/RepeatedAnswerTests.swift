import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// `x² − 1`, which the engine gives back as it was typed, shows a quiet
/// mark rather than itself again.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct RepeatedAnswerTests {
    @Test func xSquaredLessOneGivenBackAsItWasIsNotDrawnAgain() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let simplify = EngineRequest(operation: .simplify, expression: meaning, arguments: [])
        let engine = ScriptedEngine(script: [
            simplify: .result(EngineResult(EngineResult.Form(meaning), check: .unchecked))
        ])
        let session = try SessionTests.typed(SessionTests.squareLessOne, over: engine)
        await session.settle()
        #expect(session.lines[0].answerRepeatsTheLine)
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
