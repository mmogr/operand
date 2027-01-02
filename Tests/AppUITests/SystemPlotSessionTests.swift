import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import EngineInterface
@testable import Graph
@testable import Worksheet

/// A system of equations on the graph: each row in a colour of its own, and the solutions
/// that Solve gives marked where they cross; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SystemPlotSessionTests {
    /// `x + y = 3, x − y = 1`.
    private static let two = SolvedSystemSessionTests.two

    /// A graph on the screen, on a clock the test moves.
    @MainActor private struct Screen {
        let clock = TestClock()
        let session: Session

        init(_ keys: [String], over engine: ScriptedEngine, opening: Opening = .started) throws {
            session = Session(opening, engine: engine, clock: clock, saving: UnsavedWorksheet())
            session.graph.appear()
            session.graph.resize(to: CGSize(width: 300, height: 300))
            try PlottingSessionTests.press(keys, on: session)
        }

        /// Ends each rest on the clock until `isSo`.
        func wait(_ isSo: () -> Bool) async {
            while !isSo(), !Task.isCancelled {
                await clock.endSleeps(of: GraphMarker.rest, EngineQueue.pause)
                await Task.yield()
            }
        }

        var places: [[Double]] { session.graph.points.map { [$0.place.across, $0.place.height] } }
    }

    /// An engine whose curves are lines, and that answers each system with its pair.
    private static func engine(_ solved: [EngineRequest: [Int]] = [:]) -> ScriptedEngine {
        ScriptedEngine(
            script: solved.mapValues { pair in
                let values = zip(["x", "y"], pair).map { name, value in
                    let digits = WholeNumber(digits: "\(abs(value))", isNegative: value < 0)!
                    return Structure.operation(.equation, [.name(Name(name)!), .whole(digits)])
                }
                return .result(EngineResult(.init(.operation(.system, values)), check: .symbolic))
            }, curve: { $0 })
    }

    /// What is asked for the crossings of the last line, once `keys` are pressed.
    private static func request(_ keys: [String]) throws -> EngineRequest {
        try #require(SessionTests.typed(keys).lines.last?.crossingsToAsk)
    }

    @Test func eachRowIsDrawnInItsOwnColourInOneStepAndTheLegendSaysWhichIsWhich() async throws {
        let screen = try Screen(Self.two, over: Self.engine())
        let session = screen.session
        #expect(!session.offersPlot)
        session.openTools()
        #expect(session.offersPlot && session.lifted(session.editing) == nil)
        let (steps, caret) = (session.history.depth, session.editor.cursor)
        session.plot()
        #expect(session.history.depth == steps + 1 && session.editor.cursor == caret && !session.offersPlot)
        #expect(!session.editor.showsMatrixEdits)
        let line = session.lines[0]
        let rows = try #require(line.expression.root.system).rows.rows
        #expect(session.graph.curves.map(\.style) == [0, 1].map(CurveStyle.init(slot:)))
        #expect(session.graph.curves.allSatisfy { $0.plane?.comparison == nil && $0.height == nil })
        let entries = GraphLegend.entries(session)
        #expect(entries.map(\.typed.root) == rows && entries.allSatisfy { $0.line == line })
        #expect(
            entries.map(\.label) == ["Legend, Curve, amber, solid", "Legend, Curve, \(CurveStyle(slot: 1).spoken)"])
        #expect(entries.map(\.spoken) == ["x plus y equals 3", "x minus y equals 1"])
        #expect(session.marks(of: line).map(\.style) == entries.map(\.mark.style) && session.isDrawn(line))
        // The next line has the next colour, and an undo takes both rows away.
        try PlottingSessionTests.press(["execute", "x"], on: session)
        try PlottingSessionTests.plot(session)
        #expect(session.graph.curves.map(\.style) == (0..<3).map(CurveStyle.init(slot:)))
        while !session.graph.curves.isEmpty, session.canUndo { session.undo() }
        #expect(session.graph.curves.isEmpty && session.lines[0].expression == line.expression)
    }

    /// What is asked is what the line that Solve makes asks, and nothing else is.
    @Test func theMarksAreTheSolutionsSolveGives() async throws {
        let request = try Self.request(Self.two)
        let solving = try SessionTests.typed(Self.two)
        solving.openTools()
        try #require(solving.tools(plot: {}, showExample: { _ in }).first).action()
        #expect(solving.lines[1].state == .waiting(request))
        let engine = Self.engine([request: [2, 1]])
        let screen = try Screen(Self.two, over: engine)
        let session = screen.session
        try PlottingSessionTests.plot(session)
        await screen.wait { !session.graph.points.isEmpty }
        let point = session.graph.points[0]
        #expect(screen.places == [[2, 1]] && point.title == "Intersection" && session.graph.places.count == 1)
        #expect(point.curves == session.graph.curves.map(\.id) && session.plotSentence(of: session.lines[0]) == nil)
        #expect(await engine.events.filter { if case .began = $0 { true } else { false } } == [.began(request)])
        #expect(!(await engine.events.contains { if case .beganPoints = $0 { true } else { false } }))
        // It goes to the lines as any point does, beneath the system.
        let added = try #require(session.add(point))
        #expect(session.lines.map(\.id) == [session.lines[0].id, added])
        #expect(session.lines[1].expression.spokenForm() == "open bracket 2 comma 1 close bracket")
        session.undo()
        session.unplot(session.lines[0].id)
        #expect(session.graph.points.isEmpty && session.graph.curves.isEmpty)
    }

    /// The marks go as the line changes, and come back with what it was.
    @Test func aChangeOfTheLineTakesTheMarksAwayUntilTheyAreAskedForAgain() async throws {
        let longer = Self.two + ["9"]
        let engine = Self.engine([try Self.request(Self.two): [2, 1], try Self.request(longer): [11, -8]])
        let screen = try Screen(Self.two, over: engine)
        let session = screen.session
        session.openTools()
        session.plot()
        await screen.wait { !session.graph.points.isEmpty }
        let first = session.graph.curves[0]
        try PlottingSessionTests.press(["9"], on: session)
        try #require(session.graph.points.isEmpty && session.graph.curves.count == 2)
        #expect(session.graph.curves[0] == first && session.graph.curves[1].line != first.line)
        await screen.wait { !session.graph.points.isEmpty }
        #expect(screen.places == [[11, -8]])
        session.undo()
        await screen.wait { screen.places == [[2, 1]] }
        // A row that cannot be read yet leaves the line with its number and nothing drawn.
        session.openTools()
        session.apply(.addRow)
        #expect(session.graph.curves.isEmpty && session.graph.points.isEmpty && session.lines[0].plot == 0)
    }

    @Test func aSliderARowUsesMovesItAndTheMarksAreAskedForOnceItRests() async throws {
        let keys = { (value: String) in
            ["a", "defined as", value, "execute", "system of equations", "x", "equals", "a", "next slot"]
                + ["y", "equals", "1"]
        }
        let (one, five) = (try Self.request(keys("1")), try Self.request(keys("5")))
        let engine = Self.engine([one: [1, 1], five: [5, 1]])
        let screen = try Screen(keys("1"), over: engine)
        let session = screen.session
        try PlottingSessionTests.plot(session)
        await screen.wait { screen.places == [[1, 1]] }
        let window = session.graph.window
        session.startSliding(try #require(session.sliders.first?.id))
        for value in ["2", "3", "4", "5"] { session.slide(to: try #require(PlainNumber(text: value))) }
        #expect(session.graph.points.isEmpty && session.graph.curves.count == 2)
        session.endSliding()
        await screen.wait { screen.places == [[5, 1]] }
        #expect(session.graph.window == window)
        #expect(
            await engine.events.filter { if case .began = $0 { true } else { false } } == [.began(one), .began(five)])
    }

    @Test func aPlottedSystemIsAsItWasOnceItIsSavedAndOpened() async throws {
        let engine = Self.engine([try Self.request(Self.two): [2, 1]])
        let store = MemoryStore()
        let first = Session(.started, engine: engine, saving: store)
        try PlottingSessionTests.press(["x", "execute"] + Self.two, on: first)
        try PlottingSessionTests.plot(first)
        first.tap(first.lines[0].id, at: Cursor(slot: .root, offset: 1))
        try PlottingSessionTests.plot(first)
        await first.settle()
        let screen = try Screen([], over: engine, opening: try await store.opening())
        let session = screen.session
        session.start()
        #expect(session.graph.curves == first.graph.curves && session.graph.curves.count == 3)
        #expect(session.graph.curves.map(\.style) == [2, 0, 1].map(CurveStyle.init(slot:)))
        await screen.wait { screen.places == [[2, 1]] }
    }

    /// Each row that is not drawn says so, and the others are.
    @Test func aRowThatCannotBeDrawnSaysSoAndTheOthersAreDrawn() async throws {
        let more = Self.two + ["system of equations", "x", "plus", "y", "plus", "z", "equals", "5"]
        let screen = try Screen(more, over: Self.engine())
        let session = screen.session
        try PlottingSessionTests.plot(session)
        let line = session.lines[0]
        #expect(session.graph.curves.count == 2 && GraphLegend.entries(session).count == 2)
        #expect(session.marks(of: line).map(\.isDrawn) == [true, true, false] && session.lines.count == 1)
        let row = "Row 3: z has no value here, so it is not plotted."
        #expect(session.plotSentence(of: line) == row)
        await screen.wait { session.plotSentence(of: line) != row }
        #expect(
            session.plotSentence(of: line) == "\(row) \(Sentence.couldNotDoThis.text) No crossing is marked.")
        // None at all, and an inequality among them: no Plot, as before.
        for keys in [
            ["system of equations", "a", "equals", "z", "next slot", "z", "equals", "1"],
            ["system of equations", "x", "equals", "1", "next slot", "y", "is less than", "1"],
        ] {
            let other = try SessionTests.typed(keys)
            try SessionTests.selectAll(other)
            #expect(!other.offersPlot && other.lines[0].crossingsToAsk == nil, "\(keys)")
        }
    }

    /// A system that is solved and then made one with no solution, and one of a line twice.
    @Test func aSystemWithNoCrossingDrawsItsRowsAndSaysWhy() async throws {
        let request = try Self.request(Self.two)
        let free = Structure.operation(
            .free, [.whole(WholeNumber(digits: "1")!)])
        let endless = Structure.operation(
            .system, ["x", "y"].map { .operation(.equation, [.name(Name($0)!), free]) })
        let replies: [(ScriptedEngine.Reply, String)] = [
            (.failure(.cannotSolve), "\(Sentence.cannotSolve.text) No crossing is marked."),
            (
                .result(EngineResult(.init(endless), check: .symbolic)),
                "There is no end of solutions. No crossing is marked."
            ),
        ]
        for (reply, sentence) in replies {
            let engine = ScriptedEngine(script: [request: reply], curve: { $0 })
            let screen = try Screen(Self.two, over: engine)
            let session = screen.session
            try PlottingSessionTests.plot(session)
            await screen.wait { session.plotSentence(of: session.lines[0]) != nil }
            #expect(session.plotSentence(of: session.lines[0]) == sentence)
            #expect(session.graph.points.isEmpty && session.isDrawn(session.lines[0]))
        }
    }
}
