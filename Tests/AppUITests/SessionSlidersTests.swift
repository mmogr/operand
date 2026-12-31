import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// A drag of a slider redraws the curves at each value, asks the engine for
/// no line until it rests or ends, and is one step to undo; against the
/// scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionSlidersTests {
    /// `a := 1` that Plot added, `a·x + 1` plotted, and a line that uses
    /// `a` and asks the engine, with drags resting on `clock`.
    private static func plotted(
        _ engine: ScriptedEngine = PlottingSessionTests.engine(), clock: TestClock = TestClock()
    ) async throws -> (session: Session, slider: LineID) {
        let session = Session(engine: engine, clock: clock)
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.press(["a", "times", "x", "plus", "1"], on: session)
        try PlottingSessionTests.plot(session)
        session.execute()
        try PlottingSessionTests.press(["square root", "a"], on: session)
        await session.settle()
        await session.graph.settle()
        return (session, try #require(session.sliders.first?.id))
    }

    private static func slide(_ session: Session, to text: String) throws {
        session.slide(to: try #require(PlainNumber(text: text)))
    }

    private static func root(of value: String) throws -> EngineRequest {
        EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["sqrt",\#(value)]"#), arguments: [])
    }

    private static func height(_ value: String) -> [String?] { [#"["add",["mul",\#(value),"x"],1]"#] }

    @Test func eachValueOfADragMovesTheCurveAndTheEngineIsAskedForNoLineUntilItEnds() async throws {
        let engine = PlottingSessionTests.engine()
        let (session, slider) = try await Self.plotted(engine)
        let (depth, line) = (session.history.depth, session.lines[2].id)
        let before = await engine.events.filter { if case .began = $0 { true } else { false } }
        session.startSliding(slider)
        for (text, exact) in [("1.2", #"["div",6,5]"#), ("-0.3", #"["div",-3,10]"#), ("0", "0"), ("2", "2")] {
            try Self.slide(session, to: text)
            #expect(PlottingSessionTests.heights(session) == Self.height(exact) && session.graph.drawn.count == 1)
            await session.settle()
            await session.graph.settle()
            // The line has no answer, and not the one of the value before.
            #expect(session.history.present.line(line)?.state == .waiting(try Self.root(of: exact)))
        }
        #expect(await engine.events.filter { if case .began = $0 { true } else { false } } == before)
        #expect(session.isSliding)
        session.endSliding()
        #expect(!session.isSliding)
        await session.settle()
        #expect(await engine.events.contains(.began(try Self.root(of: "2"))))
        #expect(session.history.depth == depth + 1 && session.sliders.map(\.value.text) == ["2"])
        session.undo()
        #expect(session.sliders.map(\.value.text) == ["1"] && session.history.depth == depth)
        #expect(PlottingSessionTests.heights(session) == Self.height("1"))
    }

    @Test func aDragThatRestsHasItsLinesWorkedOutAndGoesOnAsTheSameStep() async throws {
        let engine = PlottingSessionTests.engine()
        let clock = TestClock()
        let (session, slider) = try await Self.plotted(engine, clock: clock)
        let depth = session.history.depth
        session.startSliding(slider)
        try Self.slide(session, to: "3")
        await session.settle()
        await clock.waitUntilSleeping(1)
        await clock.move(by: Session.rest)
        await engine.wait(for: .began(try Self.root(of: "3")))
        try Self.slide(session, to: "5")
        await session.settle()
        #expect(await !engine.events.contains(.began(try Self.root(of: "5"))))
        session.endSliding()
        await session.settle()
        #expect(await engine.events.contains(.began(try Self.root(of: "5"))))
        #expect(session.history.depth == depth + 1)
    }

    /// The answer, 6/5, can make the row taller than the number the slider shows.
    @Test func theSlidersLineShowsItsAnswerAgainAsAnAnswerIsTakenIn() async throws {
        let clock = TestClock()
        let (session, slider) = try await Self.plotted(clock: clock)
        var rests = 0
        session.takingIn = { change in
            let wasMoving = session.held.moving != nil
            change()
            if wasMoving, session.held.moving == nil { rests += 1 }
        }
        session.startSliding(slider)
        try Self.slide(session, to: "3")
        await clock.waitUntilSleeping(1)
        await clock.move(by: Session.rest)
        while session.held.moving != nil { await Task.yield() }
        #expect(rests == 1, "The slider rested")
        try Self.slide(session, to: "1.2")
        session.endSliding()
        #expect(rests == 2 && session.held.moving == nil, "The finger lifted")
    }

    /// The finger that drags may still be down.
    @Test func anUndoOrAnotherChangeInTheMiddleOfADragEndsIt() async throws {
        let engine = PlottingSessionTests.engine()
        let (session, slider) = try await Self.plotted(engine)
        session.startSliding(slider)
        try Self.slide(session, to: "3")
        session.undo()
        try Self.slide(session, to: "4")
        #expect(session.sliders.map(\.value.text) == ["1"] && session.canRedo)
        session.redo()
        await session.settle()
        #expect(session.sliders.map(\.value.text) == ["3"])
        #expect(await engine.events.contains(.began(try Self.root(of: "3"))))
        session.startSliding(slider)
        try Self.slide(session, to: "6")
        try PlottingSessionTests.press(["plus", "1"], on: session)
        try Self.slide(session, to: "7")
        #expect(session.sliders.map(\.value.text) == ["6"])
        // The definition deleted in the middle of one takes the slider.
        session.startSliding(slider)
        try Self.slide(session, to: "8")
        session.apply(.removeLine(slider))
        try Self.slide(session, to: "9")
        #expect(session.sliders.isEmpty && session.graph.curves.isEmpty)
        session.undo()
        #expect(session.sliders.map(\.value.text) == ["8"])
        await session.settle()
        #expect(session.sliders.map(\.value.text) == ["8"])
    }

    @Test func aTitleEditedInTheMiddleOfADragEndsIt() async throws {
        let (session, slider) = try await Self.plotted()
        let depth = session.history.depth
        session.startSliding(slider)
        try Self.slide(session, to: "3")
        session.retitle(try #require(session.history.present.sections.first?.id), "Waves")
        try Self.slide(session, to: "4")
        #expect(session.sliders.map(\.value.text) == ["3"] && session.history.depth == depth + 2)
    }

    /// The line set aside while the slot is filled in is as the drag left it.
    @Test func askingForAReplacementOnTheSlidersLineEndsTheDragAndCancelKeepsItsValue() async throws {
        let (session, slider) = try await Self.plotted()
        session.tap(slider, at: try #require(session.history.present.line(slider)?.expression.places.last))
        session.startSliding(slider)
        try Self.slide(session, to: "3")
        session.doubleTap(slider, at: Cursor(slot: .root, offset: 0))
        session.run(try #require(session.offers.first { $0.badge == "Substitute for a" }))
        try Self.slide(session, to: "4")
        session.cancelReplacement()
        #expect(session.sliders.map(\.value.text) == ["3"])
        #expect(session.editor.tree == session.history.present.line(slider)?.expression)
    }

    /// The finger is still down after the undo, and moves on.
    @Test func aFingerThatMovesOnAfterAnUndoMakesAStepOfItsOwn() async throws {
        let (session, slider) = try await Self.plotted()
        let depth = session.history.depth
        session.startSliding(slider)
        for text in ["3", "4"] { session.drag(slider, to: try #require(PlainNumber(text: text))) }
        #expect(session.history.depth == depth + 1)
        session.undo()
        for text in ["5", "6"] { session.drag(slider, to: try #require(PlainNumber(text: text))) }
        session.endSliding()
        #expect(session.sliders.map(\.value.text) == ["6"] && session.history.depth == depth + 1)
        session.undo()
        #expect(session.sliders.map(\.value.text) == ["1"])
    }

    @Test func eachAdjustmentIsAStepAndNoOtherSliderMovesDuringADrag() async throws {
        let (session, slider) = try await Self.plotted()
        let depth = session.history.depth
        for text in ["2", "3"] { session.set(slider, to: try #require(PlainNumber(text: text))) }
        #expect(session.history.depth == depth + 2 && session.canSlide(session.editing))
        session.startSliding(slider)
        #expect(session.canSlide(slider) && !session.canSlide(session.editing))
        session.endSliding()
        #expect(session.canSlide(session.editing))
    }

    /// The key after a drag goes on from the value the slider typed.
    @Test func aSliderOfTheLineTheKeypadEditsLeavesNoOldValueForTheNextKey() async throws {
        let (session, slider) = try await Self.plotted()
        session.tap(slider, at: try #require(session.history.present.line(slider)?.expression.places.last))
        session.startSliding(slider)
        try Self.slide(session, to: "0.4")
        session.endSliding()
        try PlottingSessionTests.press(["5"], on: session)
        #expect(session.sliders.map(\.value.text) == ["0.45"] && session.editing == slider)
        session.setRange(try SliderRange(from: "2", to: "3"), of: slider)
        try PlottingSessionTests.press(["5"], on: session)
        #expect(session.sliders.map(\.value.text) == ["25"])
        #expect(session.sliders.map(\.range) == [try SliderRange(from: "2", to: "25")])
    }

    /// The system may take the touch away with no end to the drag.
    @Test func aDragLeftWithTheAppIsSavedAndOpensWithItsValueAndRange() async throws {
        let store = MemoryStore()
        let session = Session(.started, engine: PlottingSessionTests.engine(), saving: store)
        try PlottingSessionTests.press(["a", "times", "x"], on: session)
        try PlottingSessionTests.plot(session)
        let slider = try #require(session.sliders.first?.id)
        let range = try SliderRange(from: "0", to: "5")
        session.setRange(range, of: slider)
        session.startSliding(slider)
        try Self.slide(session, to: "2.5")
        session.saveNow()
        await session.settle()
        let next = Session(try await store.opening(), engine: PlottingSessionTests.engine(), saving: store)
        #expect(next.sliders == session.sliders && next.sliders.map(\.range) == [range])
        #expect(next.sliders.map(\.value.text) == ["2.5"])
        #expect(PlottingSessionTests.heights(next).isEmpty)
        next.start()
        #expect(PlottingSessionTests.heights(next) == [#"["mul",["div",5,2],"x"]"#])
    }

    @Test func aCurveThatTakesTheNameThroughADefinitionFollowsWhileTheSliderMoves() async throws {
        let session = Session(engine: PlottingSessionTests.engine())
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.press(
            ["a", "defined as", "2", "execute", "b", "defined as", "3", "times", "a", "execute", "b", "times", "x"],
            on: session)
        await session.settle()
        try PlottingSessionTests.plot(session)
        await session.graph.settle()
        session.startSliding(session.lines[0].id)
        for (text, height) in [("3", "9"), ("4", "12")] {
            try Self.slide(session, to: text)
            // The curve there was stays until there is the next.
            #expect(PlottingSessionTests.heights(session) == [nil] && session.graph.drawn.count == 1)
            await session.settle()
            #expect(PlottingSessionTests.heights(session) == [#"["mul",\#(height),"x"]"#])
            await session.graph.settle()
        }
    }

    private static func derivative(_ factor: String) -> String {
        #"["derivative",["mul",\#(factor),["pow","x",2]],"x"]"#
    }

    @Test func aCurveOfAnAnswerOfTheEnginesStaysUntilTheSliderRests() async throws {
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for (value, answer) in [("2", #"["mul",4,"x"]"#), ("3", #"["mul",6,"x"]"#)] {
            let request = EngineRequest(
                operation: .simplify, expression: try SessionTests.structure(Self.derivative(value)), arguments: [])
            script[request] = .result(EngineResult(.init(try SessionTests.structure(answer)), check: .unchecked))
        }
        let clock = TestClock()
        let session = Session(engine: ScriptedEngine(script: script, curve: { $0 }), clock: clock)
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.press(["a", "defined as", "2", "execute", "x"], on: session)
        session.apply(.editLine(session.editing, try SessionTests.tree(Self.derivative(#""a""#))))
        await session.settle()
        session.apply(.plotLine(session.editing))
        await session.graph.settle()
        #expect(PlottingSessionTests.heights(session) == [#"["mul",4,"x"]"#])
        session.startSliding(session.lines[0].id)
        try Self.slide(session, to: "3")
        await session.settle()
        #expect(PlottingSessionTests.heights(session) == [nil] && session.graph.drawn.count == 1)
        session.endSliding()
        await session.settle()
        #expect(PlottingSessionTests.heights(session) == [#"["mul",6,"x"]"#] && session.graph.drawn.count == 1)
        await clock.waitUntilSleeping(0)
    }
}
