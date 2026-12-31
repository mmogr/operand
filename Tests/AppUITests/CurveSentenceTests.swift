import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// Why a plotted line has no curve is said beneath it, once: not again where the
/// line says it itself.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct CurveSentenceTests {
    @Test func aLineTheEngineCannotDrawSaysSoAndKeepsItsMark() async throws {
        // The engine answers the line and has no heights for its curve, so what is
        // said is of the curve. The graph says it, and the session takes that in after.
        let request = EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["pow","x",2]"#), arguments: [])
        let result = EngineResult(.init(request.expression), check: .unchecked)
        let session = try PlottingSessionTests.typed(
            PlottingSessionTests.square, over: ScriptedEngine(script: [request: .result(result)]))
        try PlottingSessionTests.plot(session)
        await session.settle()
        await session.graph.settle()
        await session.settle()
        #expect(session.lines[0].state == .answered(.result(result), for: request))
        #expect(session.plotSentence(of: session.lines[0]) == ScriptedEngine.unscripted.text)
        #expect(!session.isDrawn(session.lines[0]) && session.lines[0].plot == 0)
        session.undo()
        #expect(session.plotSentence(of: session.lines[0]) == nil)
    }

    @Test func aSentenceTheLineSaysItselfIsNotSaidAgainOfItsCurve() async throws {
        let session = try SessionTests.typed(
            PlottingSessionTests.square + ["next slot", "minus", "3"], over: AbsentEngine())
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.plot(session)
        await session.settle()
        await session.graph.settle()
        await session.settle()
        let line = session.lines[0]
        #expect(session.graph.sentence(of: line.id.value) == line.state.sentence && line.state.sentence != nil)
        #expect(session.plotSentence(of: line) == nil && !session.isDrawn(line))
    }
}
