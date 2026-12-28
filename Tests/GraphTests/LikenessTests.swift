import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import EngineInterface
@testable import Graph
@testable import Plotting

/// Two curves the engine shows to be the same are said to be, on the later
/// one's line. The engine is scripted: every curve is level at 0, so each two
/// are the same wherever it says so.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct LikenessTests {
    /// A graph on the screen, on a clock the test moves, whose engine says two
    /// curves are the same in the places `isSame` gives.
    @MainActor private struct Screen {
        let engine: ScriptedEngine
        let clock = TestClock()
        let model: GraphModel

        init(
            curve: @escaping @Sendable (Double) -> Double? = { _ in 0 },
            isSame: @escaping @Sendable (Range<Double>) -> Bool
        ) {
            engine = ScriptedEngine(
                curve: curve,
                points: { request in
                    let same = request.places.indices.filter { request.meeting != nil && isSame(request.places[$0]) }
                    return .found(FoundPoints([], looked: request.places.count, same: same))
                })
            model = GraphModel(EngineQueue(engine), clock: clock)
            model.appear()
            model.resize(to: GraphModelTests.size)
        }

        /// Lets the graph rest, so that it asks, and waits until it is as `isSo`
        /// says.
        func rest(until isSo: (GraphModel) -> Bool) async {
            await rest()
            while !isSo(model), !Task.isCancelled { await Task.yield() }
        }

        /// Lets the graph rest, and waits until it has taken in all it is told of
        /// the first two curves, which are not shown to be the same. A third is
        /// to be shown: the graph asks again about the stretches of each two in
        /// turn, and about the next two only once it is done with the last.
        func restUntilTheFirstTwoAreDone() async {
            await rest()
            while await askedAgain < 2, !Task.isCancelled { await Task.yield() }
        }

        private func rest() async {
            await model.settle()
            await clock.waitUntilSleeping(1)
            await clock.move(by: GraphMarker.rest)
        }

        /// How many pairs of curves the engine was asked again about.
        private var askedAgain: Int {
            get async {
                let pairs = await engine.events.compactMap { event -> [Structure?]? in
                    guard case .beganPoints(let request) = event, request.solving != nil else { return nil }
                    return [request.expression, request.meeting]
                }
                return Set(pairs).count
            }
        }
    }

    private static func curve(_ id: Int, value: Int? = nil) -> PlottedCurve {
        let name = GraphModel.usualName
        let number = WholeNumber(digits: String(value ?? id)).map(Structure.whole) ?? .name(name)
        return PlottedCurve(
            id: id, style: CurveStyle(slot: id - 1), line: .empty,
            height: .init(.operation(.add, [.name(name), number]), over: name))
    }

    private static func sentence(_ along: String, as style: String = "amber, solid") -> String {
        "The same as the \(style) curve \(along), wherever both have a value."
    }

    @Test func theLaterOfTwoThatAreTheSameSaysSoAndNamesTheFirst() async {
        let screen = Screen { _ in true }
        screen.model.show([Self.curve(1), Self.curve(2), Self.curve(3)])
        #expect(screen.model.likeness(of: 2) == nil)
        // The third's with the second is shown last, and is read once the first
        // is gone.
        await screen.rest { $0.alike.count == 3 }
        #expect(screen.model.likeness(of: 1) == nil)
        let same = Self.sentence("from x = −9.9 to 9.9")
        #expect(screen.model.likeness(of: 2) == same && screen.model.said == [2: same, 3: same])
        // Its line goes with the first, and the third then names the second.
        screen.model.show([Self.curve(2), Self.curve(3)])
        #expect(screen.model.likeness(of: 2) == nil)
        #expect(screen.model.likeness(of: 3) == Self.sentence("from x = −9.9 to 9.9", as: "blue, dashed"))
        #expect(screen.model.said == [3: Self.sentence("from x = −9.9 to 9.9", as: "blue, dashed")])
    }

    /// It is as true wherever the window is, so no line moves under a drag.
    @Test func itStaysAsItIsWhileTheGraphMovesAndIsSaidAgainOnceItRests() async {
        let screen = Screen { $0.upperBound < 25 }
        screen.model.show([Self.curve(1), Self.curve(2), Self.curve(3)])
        let first = Self.sentence("from x = −9.9 to 9.9")
        await screen.rest { $0.likeness(of: 2) == first }
        #expect(screen.model.likeness(of: 2) == first)
        for _ in 0..<10 {
            screen.model.pan(by: CGSize(width: -GraphModelTests.size.width / 20, height: 0))
            #expect(screen.model.likeness(of: 2) == first)
            await screen.model.settle()
            #expect(screen.model.likeness(of: 2) == first)
        }
        let second = Self.sentence("from x = 0.1 to 19.9")
        await screen.rest { $0.likeness(of: 2) == second }
        #expect(screen.model.likeness(of: 2) == second)
        // Where it is not shown again, what was is still true.
        screen.model.pan(by: CGSize(width: -GraphModelTests.size.width * 2, height: 0))
        await screen.restUntilTheFirstTwoAreDone()
        #expect(screen.model.window.across.lowerBound > 30)
        #expect(screen.model.likeness(of: 2) == second)
    }

    @Test func itGoesAtOnceWithTheHeightOfEither() async {
        for (first, second) in [(7, 2), (1, 7)] {
            let screen = Screen { _ in true }
            screen.model.show([Self.curve(1), Self.curve(2)])
            await screen.rest { $0.likeness(of: 2) != nil }
            #expect(screen.model.likeness(of: 2) != nil)
            screen.model.show([Self.curve(1, value: first), Self.curve(2, value: second)])
            #expect(screen.model.likeness(of: 2) == nil)
        }
    }

    /// A curve with a break has a stretch on each side of it.
    @Test func whereItIsInPartsItSaysPartsAndWhereItIsNotShownItSaysNothing() async {
        let broken = Screen(curve: { abs($0 - 1) < 0.01 ? nil : 0 }, isSame: { _ in true })
        broken.model.show([Self.curve(1), Self.curve(2)])
        let parts = Self.sentence("along parts of x from −9.9 to 9.9")
        await broken.rest { $0.likeness(of: 2) == parts }
        #expect(broken.model.likeness(of: 2) == parts)
        let apart = Screen { _ in false }
        apart.model.show([Self.curve(1), Self.curve(2), Self.curve(3)])
        await apart.restUntilTheFirstTwoAreDone()
        #expect(apart.model.likeness(of: 2) == nil)
    }
}
