import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import EngineInterface
@testable import Graph
@testable import Worksheet

/// A marked point is taken to the lines by its label's button or by a drop,
/// and both put the same line in; against the scripted engine, which marks
/// x² − 2 at √2 alone.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionPointsTests {
    /// A graph on the screen with its point marked, on a clock the test moves.
    @MainActor private struct Screen {
        let engine: ScriptedEngine
        let clock = TestClock()
        let session: Session

        /// The curve's line, with 7 beneath it, which is edited. The point's
        /// exact form is held until it is released.
        init(isHeightKnown: Bool = true) async throws {
            engine = ScriptedEngine(
                curve: { $0 * $0 - 2 }, holdsPoints: { $0.solving != nil },
                points: { SessionPointsTests.reply(to: $0, isHeightKnown: isHeightKnown) })
            session = Session(engine: engine, clock: clock)
            session.graph.appear()
            session.graph.resize(to: CGSize(width: 300, height: 300))
            try PlottingSessionTests.press(PlottingSessionTests.square + ["next slot", "minus", "2"], on: session)
            try PlottingSessionTests.plot(session)
            try PlottingSessionTests.press(["execute", "7"], on: session)
            await wait { !$0.isEmpty }
        }

        /// Ends each rest on the clock until the points are as `isSo` says.
        func wait(_ isSo: ([GraphPoint]) -> Bool) async {
            while !isSo(session.graph.points), !Task.isCancelled {
                await clock.endSleeps(of: GraphMarker.rest, EngineQueue.pause)
                await Task.yield()
            }
        }

        /// Ends each rest until the exact form is asked for, and gives it. It is
        /// asked for after a rest on the clock where a line's result came first.
        func solve() async {
            var asked: PointsRequest?
            while asked == nil, !Task.isCancelled {
                await clock.endSleeps(of: GraphMarker.rest, EngineQueue.pause)
                await Task.yield()
                asked = await engine.events.lazy.compactMap {
                    if case .beganPoints(let request) = $0, request.solving != nil { request } else { nil }
                }.first
            }
            if let asked { await engine.release(asked) }
            await wait { $0.first?.across.value.forms[0].isApproximate == false }
        }
    }

    nonisolated private static func reply(to request: PointsRequest, isHeightKnown: Bool) -> PointsReply {
        guard request.places.contains(where: { $0.contains(2.0.squareRoot()) }) else {
            return .found(FoundPoints([], looked: request.places.count))
        }
        let decimal = EngineResult.Form(
            .decimal(WholeNumber(digits: "141421356237309504880168872421")!, scale: 29), isApproximate: true)
        let root = EngineResult.Form(.operation(.sqrt, [.whole(WholeNumber(digits: "2")!)]))
        let across =
            request.solving == nil
            ? EngineResult(decimal, check: .numeric) : EngineResult(root, otherForms: [decimal], check: .symbolic)
        let zero = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
        let point = CurvePoint([.root], across: across, height: isHeightKnown ? zero : nil)
        return .found(FoundPoints([point], looked: request.places.count))
    }

    /// The point, marked.
    static func marked() async throws -> GraphPoint { try await Screen().session.graph.points[0] }

    private static func isRounded(_ line: Worksheet::Line) -> Bool {
        line.expression.spokenForm(rounded: line.rounded)
            == "open bracket approximately 1 point 4 1 4 2 1 3 5 6 2 comma 0 close bracket"
    }

    @Test func aPointAddedIsALineStraightBelowItsCurvesAndOneStep() async throws {
        let session = try await Screen().session
        let (before, steps) = (session.lines.map(\.id), session.history.depth)
        let added = try #require(session.add(session.graph.points[0]))
        #expect(session.lines.map(\.id) == [before[0], added, before[1]] && session.editing == before[1])
        #expect(Self.isRounded(session.lines[1]))
        #expect(session.history.depth == steps + 1)
        session.undo()
        #expect(session.lines.map(\.id) == before)
    }

    @Test func aPointWithNoKnownHeightIsNeitherLiftedNorAdded() async throws {
        let session = try await Screen(isHeightKnown: false).session
        let point = session.graph.points[0]
        #expect(point.height == nil && LiftedPoint(point) == nil)
        #expect(session.add(point) == nil && session.lines.count == 2)
    }

    @Test func onlyAPointTheGraphStillMarksIsTakenWhereItIsDropped() async throws {
        let session = try await Screen().session
        let lifted = try #require(LiftedPoint(session.graph.points[0]))
        for dropped in [[], [lifted, lifted]] { #expect(session.drop(dropped) == nil) }
        #expect(session.lines.count == 2)
        let added = try #require(session.drop([lifted]))
        #expect(session.lines[1].id == added && Self.isRounded(session.lines[1]))
        session.undo()
        session.unplot(session.lines[0].id)
        #expect(session.drop([lifted]) == nil && session.lines.count == 2)
    }

    @Test func aPointWhoseExactFormCameWhileItWasHeldIsAddedAsThat() async throws {
        let screen = try await Screen()
        let lifted = try #require(LiftedPoint(screen.session.graph.points[0]))
        await screen.solve()
        #expect(screen.session.drop([lifted]) != nil)
        let line = screen.session.lines[1]
        #expect(line.rounded.isEmpty)
        #expect(line.expression.spokenForm() == "open bracket the square root of 2 comma 0 close bracket")
    }

    @Test func aPointAddedToAFoldedSectionUnfoldsIt() async throws {
        let session = try await Screen().session
        session.insertDivider()
        let first = session.history.present.sections[0].id
        session.toggle(first)
        #expect(session.folding.isFolded(first))
        #expect(session.add(session.graph.points[0]) != nil && !session.folding.isFolded(first))
    }
}
