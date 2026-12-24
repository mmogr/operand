import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// Two plotted lines whose curves the engine shows to be the same; it is
/// scripted to say so of any two.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SameCurveSessionTests {
    @Test func aLineWhoseCurveIsTheSameAsAnEarlierOnesSaysSoAndIsDrawn() async throws {
        let clock = TestClock()
        let engine = ScriptedEngine(
            curve: { _ in 0 },
            points: { .found(FoundPoints([], looked: $0.places.count, same: Array($0.places.indices))) })
        let session = Session(engine: engine, clock: clock)
        try PlottingSessionTests.press(
            PlottingSessionTests.square + ["next slot", "execute", "x", "times", "x"], on: session)
        for line in session.lines { session.apply(.plotLine(line.id)) }
        session.graph.resize(to: CGSize(width: 300, height: 300))
        session.graph.appear()
        await session.settle()
        await session.graph.settle()
        while session.plotSentence(of: session.lines[1]) == nil, !Task.isCancelled {
            await clock.move(by: .milliseconds(250))
            await Task.yield()
        }
        #expect(
            session.lines.map(session.plotSentence) == [
                nil,
                "The same as the amber, solid curve from x = −9.9 to 9.9, wherever both have a value.",
            ])
        #expect(session.lines.allSatisfy(session.isDrawn))
        session.unplot(session.lines[0].id)
        #expect(session.plotSentence(of: session.lines[1]) == nil)
    }
}
