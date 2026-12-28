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
    static let same = "The same as the amber, solid curve from x = −9.9 to 9.9, wherever both have a value."

    /// x² and x·x, both plotted, on a graph that is shown, once the second says
    /// that its curve is the first's.
    private static func alike() async throws -> (session: Session, clock: TestClock) {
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
        await says(session, on: clock)
        return (session, clock)
    }

    /// Returns once the graph has rested on `clock` and the second line says
    /// something of its curve.
    private static func says(_ session: Session, on clock: TestClock) async {
        await session.settle()
        await session.graph.settle()
        while session.plotSentence(of: session.lines[1]) == nil, !Task.isCancelled {
            await clock.move(by: .milliseconds(250))
            await Task.yield()
        }
    }

    @Test func aLineWhoseCurveIsTheSameAsAnEarlierOnesSaysSoAndIsDrawn() async throws {
        let session = try await Self.alike().session
        #expect(session.lines.map(session.plotSentence) == [nil, Self.same])
        #expect(session.lines.allSatisfy(session.isDrawn))
        session.unplot(session.lines[0].id)
        await session.settle()
        #expect(session.plotSentence(of: session.lines[1]) == nil)
    }

    /// The sentence is a row's last line, so the lines scrolled by hand are kept in
    /// their places as it comes and as it goes. The graph says it, or no longer,
    /// in the middle of the change that moves a curve, which SwiftUI can ask for
    /// from inside its own pass, where the list is not told where its rows are.
    @Test func whatTheGraphSaysOfALineIsTakenInAsAnAnswerIsOnceTheChangeThatHadItSaidIsOver() async throws {
        let (session, clock) = try await Self.alike()
        var (isChanged, taken): (Bool, [String?]) = (false, [])
        session.takingIn = { change in
            let was = session.plotSentence(of: session.lines[1])
            change()
            let now = session.plotSentence(of: session.lines[1])
            if now != was { taken.append(isChanged ? "in the middle of the change" : now) }
        }
        isChanged = true
        session.unplot(session.lines[0].id)
        isChanged = false
        #expect(session.plotSentence(of: session.lines[1]) == Self.same)
        await session.settle()
        #expect(taken == [nil] && session.plotSentence(of: session.lines[1]) == nil)
        session.undo()
        await Self.says(session, on: clock)
        #expect(taken == [nil, Self.same])
    }
}
