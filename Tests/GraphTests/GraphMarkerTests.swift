import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import EngineInterface
@testable import Graph
@testable import Plotting

/// The graph asks for its points once it is still, and nothing while it is
/// left alone. The engine is scripted: every curve, and the difference of
/// every two, has one point, at √2.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphMarkerTests {
    private static let line = EngineRequest(
        operation: .simplify, expression: .name(GraphModel.usualName), arguments: [])

    /// A graph on the screen, on a clock the test moves.
    @MainActor private struct Screen {
        let engine: ScriptedEngine
        let queue: EngineQueue
        let clock = TestClock()
        let model: GraphModel

        init(
            holds: @escaping @Sendable (PointsRequest) -> Bool = { _ in false },
            points: @escaping @Sendable (PointsRequest) -> PointsReply = { GraphMarkerTests.reply(to: $0) }
        ) {
            engine = ScriptedEngine(
                curve: { $0 - 2.0.squareRoot() }, holdsPoints: holds, points: points)
            queue = EngineQueue(engine)
            model = GraphModel(queue, clock: clock)
            model.appear()
            model.resize(to: GraphModelTests.size)
        }

        /// Shows curves with these ids and lets the graph rest.
        func show(_ curves: [PlottedCurve]) async {
            model.show(curves)
            await rest()
        }

        func rest() async {
            await model.settle()
            await clock.waitUntilSleeping(1)
            await clock.move(by: GraphMarker.rest)
        }

        /// Waits until the points are as `isSo` says.
        func points(_ isSo: ([GraphPoint]) -> Bool) async {
            while !isSo(model.points), !Task.isCancelled { await Task.yield() }
        }

        /// The requests for points the engine was given.
        var asked: [PointsRequest] {
            get async {
                await engine.events.compactMap { if case .beganPoints(let request) = $0 { request } else { nil } }
            }
        }

        /// Waits until the engine has ended this many requests for points. The
        /// end of one that has only begun would be counted by `isQuiet`.
        func ended(_ count: Int) async {
            func isEnd(_ event: ScriptedEngine.Event) -> Bool { if case .endedPoints = event { true } else { false } }
            while await engine.events.count(where: isEnd) < count, !Task.isCancelled { await Task.yield() }
        }

        /// Whether nothing more is asked, however long the graph is left, once
        /// what it asked for has ended.
        func isQuiet() async -> Bool {
            let before = await engine.events.count
            for _ in 0..<10 {
                await clock.move(by: .seconds(60))
                for _ in 0..<200 { await Task.yield() }
            }
            return await engine.events.count == before
        }
    }

    nonisolated private static func reply(to request: PointsRequest) -> PointsReply {
        guard request.places.contains(where: { $0.contains(2.0.squareRoot()) }) else {
            return .found(FoundPoints([], looked: request.places.count))
        }
        let kind: CurvePoint.Kind = request.meeting == nil ? .root : .intersection
        return .found(
            FoundPoints([MadePoints.found([kind], isExact: request.solving != nil)], looked: request.places.count))
    }

    /// The curve `id`, of a height told from the others' by `value`.
    private static func curve(_ id: Int, value: Int? = nil, isApproximate: Bool = false) -> PlottedCurve {
        let name = GraphModel.usualName
        let number = WholeNumber(digits: String(value ?? id)).map(Structure.whole) ?? .name(name)
        return PlottedCurve(
            id: id, style: CurveStyle(slot: 0), line: .empty,
            height: .init(.operation(.add, [.name(name), number]), over: name, isApproximate: isApproximate))
    }

    nonisolated private static func areExact(_ points: [GraphPoint]) -> Bool {
        points.allSatisfy { !$0.across.value.forms[0].isApproximate }
    }

    @Test func aGraphLeftAloneIsMarkedOnceAndThenAsksNothing() async {
        let screen = Screen()
        let curves = [Self.curve(1), Self.curve(2)]
        screen.model.show(curves)
        await screen.model.settle()
        await screen.clock.waitUntilSleeping(1)
        #expect(await screen.asked.isEmpty)
        await screen.clock.move(by: GraphMarker.rest)
        await screen.points { $0.count == 3 && Self.areExact($0) }
        #expect(screen.model.points.map(\.curves) == [[1], [2], [1, 2]])
        #expect(screen.model.points.map(\.title) == ["Root", "Root", "Intersection"])
        #expect(await screen.isQuiet())

        // Nor when it is told what it knows, or a point is tapped.
        screen.model.show(curves)
        screen.model.resize(to: GraphModelTests.size)
        screen.model.select(screen.model.points[0].id)
        #expect(screen.model.selected == screen.model.points[0])
        screen.model.clearSelection()
        #expect(screen.model.selected == nil)
        #expect(await screen.isQuiet())

        // Hidden and shown again, it has what it had.
        screen.model.disappear()
        screen.model.appear()
        await screen.clock.waitUntilSleeping(1)
        #expect(await screen.isQuiet())
        #expect(screen.model.points.count == 3)
    }

    @Test func nothingIsAskedWhileItMovesOrIsOffTheScreen() async {
        let screen = Screen()
        screen.model.disappear()
        screen.model.show([Self.curve(1)])
        await screen.model.settle()
        #expect(await screen.isQuiet())
        screen.model.appear()
        for _ in 0..<5 {
            await screen.clock.waitUntilSleeping(1)
            await screen.clock.move(by: GraphMarker.rest / 2)
            screen.model.pan(by: CGSize(width: 1, height: 0))
            await screen.model.settle()
        }
        #expect(await screen.asked.isEmpty)
        await screen.rest()
        await screen.points { !$0.isEmpty && Self.areExact($0) }
        // In another window it is exact from the start.
        let solved = await screen.asked.count { $0.solving != nil }
        screen.model.pan(by: CGSize(width: 10, height: 0))
        #expect(screen.model.points.count == 1)
        let asked = await screen.asked.count
        await screen.rest()
        await screen.ended(asked + 1)
        #expect(await screen.isQuiet())
        #expect(await screen.asked.count == asked + 1)
        #expect(screen.model.points.count == 1 && Self.areExact(screen.model.points))
        #expect(await screen.asked.count { $0.solving != nil } == solved)
    }

    /// What is soon done comes before what may take long, and only the first
    /// six curves are met with one another.
    @Test func thePointsOfEveryCurveComeBeforeAnyExactFormAndSixCurvesAreMet() async {
        let screen = Screen()
        await screen.show((1...7).map { Self.curve($0) })
        await screen.points { $0.count == 7 + 15 && Self.areExact($0) }
        let asked = await screen.asked
        let kinds = asked.map { ($0.solving == nil ? 0 : 2) + ($0.meeting == nil ? 0 : 1) }
        #expect(kinds == kinds.sorted())
        #expect(Set(asked.filter { $0.meeting != nil }.map { [$0.expression, $0.meeting] }).count == 15)
        #expect(screen.model.points.filter { $0.curves.contains(7) }.map(\.curves) == [[7]])
        #expect(await screen.isQuiet())
    }

    @Test func aCurvesPointsGoAsSoonAsItsHeightChangesAndTheOthersStay() async {
        let screen = Screen()
        await screen.show([Self.curve(1), Self.curve(2)])
        await screen.points { $0.count == 3 && Self.areExact($0) }
        screen.model.select(screen.model.points[1].id)
        let kept = screen.model.points[0]
        screen.model.show([Self.curve(1), Self.curve(2, value: 9)])
        #expect(screen.model.points == [kept])
        #expect(screen.model.selected == nil)
        // It is given back as it was, and so are they.
        screen.model.show([Self.curve(1), Self.curve(2)])
        await screen.rest()
        await screen.points { $0.count == 3 && Self.areExact($0) }
        screen.model.show([])
        #expect(screen.model.points.isEmpty)
    }

    /// Exact forms a line's request stopped three times are asked for again
    /// once the graph is given its curves, as it is after each answer.
    @Test func exactFormsGivenUpForALineAreAskedForAfterIt() async {
        let screen = Screen(holds: { $0.solving != nil })
        let curves = [Self.curve(1)]
        await screen.show(curves)
        for number in 1...3 {
            while await screen.asked.count(where: { $0.solving != nil }) < number { await Task.yield() }
            _ = try? await screen.queue.submit(Self.line, for: RequestOwner(1)).result
            if number < 3 {
                await screen.clock.waitUntilSleeping(1)
                await screen.clock.move(by: .seconds(1))
            }
        }
        #expect(await screen.isQuiet())
        #expect(screen.model.points.count == 1 && !Self.areExact(screen.model.points))
        await screen.show(curves)
        while !Self.areExact(screen.model.points), !Task.isCancelled {
            for request in await screen.asked where request.solving != nil { await screen.engine.release(request) }
            await Task.yield()
        }
        #expect(await screen.isQuiet())
    }

    /// Points cut short by another request for the curve, while the graph is
    /// as it was, are asked for once it is next given its curves.
    @Test func pointsThatAreCutShortAreAskedForAfterTheNextAnswer() async throws {
        let (one, two) = (Self.curve(1), Self.curve(2))
        let expression = try #require(one.height).expression
        let screen = Screen(holds: { $0.expression == expression && $0.meeting == nil && $0.solving == nil })
        await screen.show([one, two])
        while await screen.asked.isEmpty { await Task.yield() }
        let window = await screen.queue.window(for: RequestOwner(1))
        let request = HeightsRequest(expression, of: GraphModel.usualName, at: [0])
        async let heights = screen.queue.heights(request, in: window)
        while await screen.queue.lines[.heights]?.isEmpty != false { await Task.yield() }
        await screen.engine.release(try #require(await screen.asked.first))
        #expect(try await heights.count == 1)
        await screen.points { $0.count == 2 && Self.areExact($0) }
        #expect(await screen.isQuiet())
        #expect(screen.model.points.map(\.curves) == [[2], [1, 2]])
        await screen.show([one, two])
        while screen.model.points.count < 3 || !Self.areExact(screen.model.points), !Task.isCancelled {
            for asked in await screen.asked where asked.meeting == nil && asked.solving == nil {
                await screen.engine.release(asked)
            }
            await Task.yield()
        }
        #expect(await screen.isQuiet())
    }

    /// No point of a curve that holds an approximate value is exact, nor one
    /// where another meets it.
    @Test func thePointsOfACurveWithAnApproximateValueAreApproximate() async {
        let screen = Screen()
        await screen.show([Self.curve(1), Self.curve(2, isApproximate: true)])
        await screen.points { $0.count == 3 && Self.areExact($0.filter { $0.curves == [1] }) }
        #expect(await screen.isQuiet())
        for point in screen.model.points where point.curves != [1] {
            #expect(point.across.value.forms.map(\.isApproximate) == [true])
            #expect(point.height?.value.forms.map(\.isApproximate) == [true])
        }
    }

    /// A level curve has no name of its own, and takes the other's.
    @Test func whereALevelCurveIsMetIsOverTheOthersName() async throws {
        let screen = Screen()
        let name = try #require(Name("t"))
        let level = PlottedCurve(
            id: 1, style: CurveStyle(slot: 0), line: .empty, height: .init(.name(name), over: nil))
        let other = PlottedCurve(
            id: 2, style: CurveStyle(slot: 1), line: .empty, height: .init(.name(name), over: name))
        await screen.show([level, other])
        await screen.points { $0.count == 2 && Self.areExact($0) }
        #expect(screen.model.points.map(\.curves) == [[2], [1, 2]])
        #expect(screen.model.points.map(\.across.name) == [name, name])
        #expect(screen.model.points.compactMap(\.height?.name.text) == ["y", "y"])
        #expect(await screen.asked.allSatisfy { $0.variable == name })
    }

    @Test func aCurveThatCannotBeMarkedIsDrawnWithNoneAndIsNotAskedAboutAgain() async {
        let screen = Screen(points: { _ in .failed(.cannotBeMarked) })
        await screen.show([Self.curve(1), Self.curve(2)])
        await screen.ended(2)
        #expect(await screen.isQuiet())
        screen.model.pan(by: CGSize(width: 10, height: 0))
        await screen.rest()
        #expect(await screen.isQuiet())
        #expect(await screen.asked.count == 2)
        #expect(screen.model.points.isEmpty && screen.model.drawn.count == 2)
        #expect(screen.model.sentence(of: 1) == nil)
    }

    /// A finger reaches the nearest point within 22 points of it.
    @Test func thePointUnderAFingerIsTheNearest() async throws {
        let screen = Screen()
        await screen.show([Self.curve(1)])
        await screen.points { !$0.isEmpty }
        let point = try #require(screen.model.points.first)
        let place = try #require(screen.model.position(of: point))
        #expect(abs(place.x - (200 + 20 * 2.0.squareRoot())) < 1e-9 && abs(place.y - 100) < 1e-9)
        #expect(screen.model.point(near: CGPoint(x: place.x + 21, y: place.y))?.id == point.id)
        #expect(screen.model.point(near: CGPoint(x: place.x + 16, y: place.y + 16)) == nil)
        #expect(screen.model.point(near: place, on: 1) != nil && screen.model.point(near: place, on: 2) == nil)
        screen.model.pan(by: CGSize(width: 1_000, height: 0))
        #expect(screen.model.position(of: point) == nil)
    }
}
