import Editor
import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// A tap on Plot draws the edited line's curve, which follows the line
/// through every change, and a tap on its mark takes it away; against the
/// scripted engine, whose heights are always those of x².
@MainActor @Suite(.timeLimit(.minutes(1)))
struct PlottingSessionTests {
    static let square = ["x", "power", "2"]

    static func engine() -> ScriptedEngine { ScriptedEngine(curve: { $0 * $0 }) }

    /// A session with a line typed with `keys`, on a graph with a size.
    static func typed(_ keys: [String], over engine: ScriptedEngine = engine()) throws -> Session {
        let session = try SessionTests.typed(keys, over: engine)
        session.graph.resize(to: CGSize(width: 300, height: 300))
        return session
    }

    static func plot(_ session: Session) throws {
        try SessionTests.selectAll(session)
        session.plot()
    }

    static func press(_ names: [String], on session: Session) throws {
        for name in names { session.press(try LineTests.key(name)) }
    }

    /// What each curve the graph has is of, as it is spelt.
    static func heights(_ session: Session) -> [String?] {
        session.graph.curves.map { curve in
            curve.height.flatMap { try? $0.expression.encodedExpression() }.flatMap { AnswerReader.text($0[...]) }
        }
    }

    @Test func plotIsOfferedOnTheWholeLineAndDrawsItsCurveInOneStep() async throws {
        let session = try Self.typed(Self.square)
        #expect(!session.offersPlot)
        session.selectBesideCaret()
        session.select(try #require(session.editor.path.first))
        #expect(session.editor.path.count > 1 && !session.offersPlot)
        try SessionTests.selectAll(session)
        #expect(session.offersPlot)
        let (steps, count) = (session.history.depth, session.lines.count)
        session.plot()
        #expect(!session.offersPlot && session.lines.count == count && session.history.depth == steps + 1)
        await session.graph.settle()
        #expect(session.graph.drawn.count == 1 && session.isDrawn(session.lines[0]))
        #expect(Self.heights(session) == [#"["pow","x",2]"#])
        session.unplot(session.lines[0].id)
        #expect(session.graph.curves.isEmpty && session.graph.drawn.isEmpty && session.lines[0].plot == nil)
        session.undo()
        #expect(session.graph.curves.count == 1)
        session.undo()
        #expect(session.graph.curves.isEmpty)
    }

    @Test func aLineDroppedOnTheGraphIsPlottedAsPlotDoesAndOnlyWhilePlotIsOffered() throws {
        let session = try Self.typed(Self.square + ["next slot", "execute", "x"])
        let (square, name) = (session.lines[0].id, session.lines[1].id)
        #expect(session.lifted(name) == nil)
        try SessionTests.selectAll(session)
        let lifted = try #require(session.lifted(name))
        #expect(session.lifted(square) == nil)
        let steps = session.history.depth
        for dropped in [[], [LiftedLine(square.value)], [lifted, lifted]] { #expect(!session.drop(dropped)) }
        #expect(session.history.depth == steps && session.offersPlot)
        #expect(session.drop([lifted]))
        #expect(session.history.depth == steps + 1 && session.lines.map(\.plot) == [nil, 0])
        #expect(session.editor.selection == nil && session.lifted(name) == nil)
        #expect(!session.drop([lifted]))
        session.undo()
        #expect(session.lines.map(\.plot) == [nil, nil])
        // Lifted, and then no longer wholly selected.
        #expect(!session.drop([lifted]) && session.lines.map(\.plot) == [nil, nil])
    }

    /// With the graph in the keypad's place the caret is not drawn, so a tap
    /// may fall on it.
    @Test(arguments: [["x"], ["x", "power", "2"]]) func aKeyAfterPlotAddsToTheLineAndUndoAfterPlotLeavesTheLine(
        keys: [String]
    ) throws {
        let session = try Self.typed(keys)
        try Self.plot(session)
        let plotted = session.lines[0].expression
        #expect(session.editor.selection == nil && session.editor.cursor == plotted.places.last)
        session.tap(session.editing, at: session.editor.cursor)
        #expect(session.editor.selection == nil)
        try Self.press(["1"], on: session)
        #expect(session.lines[0].expression.root.nodes.starts(with: plotted.root.nodes))
        #expect(session.lines[0].expression.root.nodes.count == plotted.root.nodes.count + 1)
        session.undo()
        #expect(session.lines[0].expression == plotted && session.lines[0].plot == 0)
        session.undo()
        #expect(session.lines[0].expression == plotted && session.lines[0].plot == nil)
        #expect(session.graph.curves.isEmpty && session.editor.tree == plotted)
        // A second tap in the same place selects, once a tap has placed the caret.
        try Self.plot(session)
        for _ in 0..<2 { session.tap(session.editing, at: session.editor.cursor) }
        #expect(session.editor.selection != nil)
    }

    @Test func theCurveFollowsItsLineAndIsNeverOfTheLineAsItWas() async throws {
        let session = try Self.typed(Self.square)
        try Self.plot(session)
        await session.graph.settle()
        session.tap(session.editing, at: session.editor.tree.places.last!)
        // Unreadable half way: the mark is kept and nothing is drawn.
        try Self.press(["plus"], on: session)
        #expect(session.graph.curves.isEmpty && session.graph.drawn.isEmpty)
        #expect(session.lines[0].plot == 0 && !session.isDrawn(session.lines[0]))
        try Self.press(["1"], on: session)
        #expect(session.graph.drawn.isEmpty && Self.heights(session) == [#"["add",["pow","x",2],1]"#])
        await session.graph.settle()
        #expect(session.graph.drawn.count == 1)
        session.undo()
        session.undo()
        #expect(session.graph.drawn.isEmpty && Self.heights(session) == [#"["pow","x",2]"#])
        session.redo()
        session.redo()
        #expect(Self.heights(session) == [#"["add",["pow","x",2],1]"#])
        session.apply(.removeLine(session.lines[0].id))
        #expect(session.graph.curves.isEmpty)
    }

    @Test func aCurveStaysWhileAValueItUsesChangesUntilItIsSampledAgain() async throws {
        let session = try Self.typed(["a", "defined as", "2", "execute", "a", "times", "x"])
        await session.settle()
        try Self.plot(session)
        await session.settle()
        await session.graph.settle()
        #expect(Self.heights(session) == [#"["mul",2,"x"]"#] && session.graph.drawn.count == 1)
        session.apply(.editLine(session.lines[0].id, try SessionTests.tree(#"["define","a",3]"#)))
        // A plain number is its own answer, so the curve waits for none.
        #expect(Self.heights(session) == [#"["mul",3,"x"]"#] && session.graph.drawn.count == 1)
        session.apply(.editLine(session.lines[0].id, try SessionTests.tree(#"["define","a",["add",2,2]]"#)))
        #expect(Self.heights(session) == [nil] && session.graph.drawn.count == 1)
        await session.settle()
        #expect(Self.heights(session) == [#"["mul",4,"x"]"#] && session.graph.drawn.count == 1)
        // With no value it is an expression in two names.
        session.apply(.removeLine(session.lines[0].id))
        #expect(session.graph.curves.isEmpty && session.graph.drawn.isEmpty)
        #expect(session.plotSentence(of: session.lines[0])?.contains("a has no value") == true)
        // Plot gives it one.
        session.tap(session.editing, at: Cursor(slot: .root, offset: 0))
        try SessionTests.selectAll(session)
        #expect(session.offersPlot)
        session.plot()
        #expect(session.lines.count == 2 && Self.heights(session) == [#"["mul",1,"x"]"#])
    }

    @Test func aDerivativeIsDrawnFromItsAnswerAndNeverFromTheAnswerOfTheLineAsItWas() async throws {
        let (square, cube) = (#"["derivative",["pow","x",2],"x"]"#, #"["derivative",["pow","x",3],"x"]"#)
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for (typed, answer) in [(square, #"["mul",2,"x"]"#), (cube, #"["mul",3,["pow","x",2]]"#)] {
            let request = EngineRequest(
                operation: .simplify, expression: try SessionTests.structure(typed), arguments: [])
            script[request] = .result(EngineResult(.init(try SessionTests.structure(answer)), check: .unchecked))
        }
        let session = try Self.typed(["1"], over: ScriptedEngine(script: script, curve: { $0 }))
        session.apply(.editLine(session.editing, try SessionTests.tree(square)))
        #expect(!session.offersPlot && session.lines[0].curve == .waiting)
        await session.settle()
        session.apply(.plotLine(session.editing))
        await session.graph.settle()
        #expect(Self.heights(session) == [#"["mul",2,"x"]"#] && session.graph.drawn.count == 1)
        session.apply(.editLine(session.editing, try SessionTests.tree(cube)))
        #expect(Self.heights(session) == [nil] && session.graph.drawn.isEmpty)
        await session.settle()
        await session.graph.settle()
        #expect(Self.heights(session) == [#"["mul",3,["pow","x",2]]"#] && session.graph.drawn.count == 1)
    }

    @Test func aLineTheEngineCannotDrawSaysSoAndKeepsItsMark() async throws {
        let session = try Self.typed(Self.square, over: ScriptedEngine())
        try Self.plot(session)
        await session.graph.settle()
        #expect(session.plotSentence(of: session.lines[0]) == ScriptedEngine.unscripted.text)
        #expect(!session.isDrawn(session.lines[0]) && session.lines[0].plot == 0)
        session.undo()
        #expect(session.plotSentence(of: session.lines[0]) == nil)
    }

    /// The scripted engine's value in the plane is the square of x, whatever
    /// the line says.
    @Test func anInequalityShadesARegionWhoseMarkIsASquareAndLeavesWithIt() async throws {
        let session = try Self.typed(["x", "is less than", "y"])
        try Self.plot(session)
        await session.graph.settle()
        let line = session.lines[0]
        #expect(session.comparison(of: line) == .less && session.isDrawn(line) && session.plotSentence(of: line) == nil)
        #expect(session.graph.curves.map(\.plane?.comparison) == [.less] && Self.heights(session) == [nil])
        #expect(session.graph.drawn.isEmpty && session.graph.planes.drawn.count == 1)
        session.unplot(line.id)
        #expect(session.graph.curves.isEmpty)
        let equation = try Self.typed(["x", "equals", "3"])
        try Self.plot(equation)
        #expect(equation.comparison(of: equation.lines[0]) == nil && equation.graph.curves.first?.plane != nil)
    }

    @Test func aSentenceTheLineSaysItselfIsNotSaidAgainOfItsCurve() async throws {
        let session = try SessionTests.typed(Self.square + ["next slot", "minus", "3"], over: AbsentEngine())
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try Self.plot(session)
        await session.settle()
        await session.graph.settle()
        let line = session.lines[0]
        #expect(session.graph.sentence(of: line.id.value) == line.state.sentence && line.state.sentence != nil)
        #expect(session.plotSentence(of: line) == nil && !session.isDrawn(line))
    }

    @Test func aCurveThatIsHeldHoldsUpNoKeyAndALineTypedMeanwhileIsAnswered() async throws {
        let request = EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["add","x",1]"#), arguments: [])
        let result = EngineResult(.init(request.expression), check: .unchecked)
        let engine = ScriptedEngine(
            script: [request: .result(result)], holdsHeights: true, curve: { $0 == 0 ? nil : 1 / $0 })
        let session = try Self.typed(["x"], over: engine)
        try Self.plot(session)
        try Self.press(["execute", "x", "plus", "1"], on: session)
        #expect(session.lines.count == 2)
        #expect(session.graph.drawn.isEmpty)
        while session.lines[1].state != .answered(.result(result), for: request) {
            for case .beganHeights(let heights) in await engine.events { await engine.release(heights) }
            await Task.yield()
        }
    }

    @Test func aPlottedLineIsSavedAndTheNextLaunchDrawsItInItsColour() async throws {
        let store = MemoryStore()
        let first = Session(.started, engine: Self.engine(), saving: store)
        try Self.press(Self.square + ["next slot", "execute", "x"], on: first)
        try Self.plot(first)
        first.tap(first.lines[0].id, at: first.lines[0].expression.places[0])
        try Self.plot(first)
        await first.settle()
        #expect(first.lines.map(\.plot) == [1, 0])
        let second = Session(try await store.opening(), engine: Self.engine(), saving: MemoryStore())
        #expect(second.graph.curves.isEmpty)
        second.start()
        #expect(second.graph.curves == first.graph.curves && second.graph.curves.count == 2)
    }

    @Test func twoLinesSavedWithOneColourAreBothDrawnAndEachMarkTakesItsOwnAway() async throws {
        let typed = try Self.typed(Self.square + ["next slot", "execute", "x"])
        try Self.plot(typed)
        typed.tap(typed.lines[0].id, at: typed.lines[0].expression.places[0])
        try Self.plot(typed)
        let text = try #require(AnswerReader.text(try typed.history.present.saved()[...]))
        let saved = Array(text.replacing(#""plot":1"#, with: #""plot":0"#).utf8)
        let session = Session(Opening(try Worksheet(saved: saved)), engine: Self.engine(), saving: MemoryStore())
        session.start()
        session.graph.resize(to: CGSize(width: 300, height: 300))
        await session.graph.settle()
        #expect(session.lines.map(\.plot) == [0, 0] && session.graph.drawn.count == 2)
        session.unplot(session.lines[0].id)
        #expect(session.lines.map(\.plot) == [nil, 0])
        #expect(session.graph.drawn.keys.map(\.self) == [session.lines[1].id.value])
    }

    @Test func theScreenRendersWithAPlottedLineAndOneThatIsNotDrawn() async throws {
        let session = try Self.typed(Self.square + ["next slot", "execute", "x"])
        try Self.plot(session)
        session.tap(session.lines[0].id, at: session.lines[0].expression.places[0])
        try Self.plot(session)
        session.apply(.editLine(session.lines[1].id, try SessionTests.tree(#"["mul","a","x"]"#)))
        await session.settle()
        await session.graph.settle()
        let view = WorksheetView(session: session, showsGraph: true).frame(width: 390, height: 844)
        #expect(ImageRenderer(content: view).cgImage != nil)
        let marks = [true, false].map { isDrawn in
            ImageRenderer(content: CurveMark(CurveStyle(slot: 0), isDrawn: isDrawn)).cgImage?.dataProvider?.data
        }
        #expect(marks[0] != nil && marks[0] != marks[1])
        #expect(CurveStyle(slot: 7).spoken == "blue, dashed and dotted")
    }
}
