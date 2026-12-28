import Editor
import EngineInterface
import ExpressionCore
import MathLayout
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// The lines above the graph are still while a slider moves: no row changes
/// height, only the definition's digits change, and a line that uses the
/// name is never without an answer.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SlidingRowsTests {
    /// The worksheet of a session in a window, as wide as a closed phone.
    @MainActor private struct Screen {
        let host: NSHostingView<WorksheetView>
        let window: NSWindow

        init(_ session: Session) {
            host = NSHostingView(rootView: WorksheetView(session: session))
            host.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
            window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
        }

        /// How tall the lines are together, once what is drawn has settled:
        /// the same twice, a tenth of a second apart. The wait ends in
        /// seconds on a busy machine.
        func height() async throws -> Double {
            var (before, now) = (-1.0, try await laidOut())
            for _ in 0..<20 where before != now { (before, now) = (now, try await laidOut()) }
            return now
        }

        /// How tall they are once they have another height than `other`, or
        /// after some seconds.
        func height(otherThan other: Double) async throws -> Double {
            var now = try await height()
            for _ in 0..<20 where now == other { now = try await laidOut() }
            return now
        }

        private func laidOut() async throws -> Double {
            for _ in 0..<5 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            return try #require(Self.lists(in: host).map { Double($0.frame.height) }.max())
        }

        private static func lists(in view: NSView) -> [NSView] {
            ((view as? NSScrollView)?.documentView.map { [$0] } ?? []) + view.subviews.flatMap(lists)
        }
    }

    private static func number(_ text: String) throws -> PlainNumber { try #require(PlainNumber(text: text)) }

    /// `a := 1`, `9 − a`, and a·x plotted, all worked out.
    private static func plotted() async throws -> (session: Session, slider: LineID) {
        let session = Session(engine: PlottingSessionTests.engine())
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.press(
            ["a", "defined as", "1", "execute", "9", "minus", "a", "execute", "a", "times", "x"], on: session)
        try PlottingSessionTests.plot(session)
        await session.settle()
        return (session, try #require(session.sliders.first?.id))
    }

    /// 1.8 is 9/5, which is taller than 2, and −10 is longer than 1.
    @Test func noRowChangesHeightUntilTheSliderRests() async throws {
        let (session, slider) = try await Self.plotted()
        let screen = Screen(session)
        let before = try await screen.height()
        session.startSliding(slider)
        for text in ["1.8", "2", "2.2", "-10", "0"] {
            session.slide(to: try Self.number(text))
            await session.settle()
            #expect(try await screen.height() == before, "\(text)")
        }
        session.slide(to: try Self.number("1.8"))
        session.endSliding()
        await session.settle()
        #expect(try await screen.height(otherThan: before) > before)
    }

    @Test func aMovingNumberIsAsWideAtEachValueWithAsManyDigitsBeforeThePoint() async throws {
        let (session, slider) = try await Self.plotted()
        let metrics = try #require(MathFont.stixTwo).metrics
        session.startSliding(slider)
        var widths: [Int: Set<Double>] = [:]
        for tenths in stride(from: -100, through: 100, by: 2) {
            session.slide(to: PlainNumber(ticks: tenths * PlainNumber.ticksInOne / 10))
            let moving = try #require(session.sliders.first)
            let before = moving.value.text.prefix { $0 != "." }.count
            let drawn = MathLayout.Layout(try #require(moving.moving), metrics: metrics)
            widths[moving.value.ticks < 0 ? -before : before, default: []].insert(
                try #require(drawn.boxes.first { $0.parent == nil }).frame.width)
        }
        #expect(widths.keys.sorted() == [-3, -2, 1, 2] && widths.values.allSatisfy { $0.count == 1 })
    }

    /// What the line at `index` shows as its answer.
    private static func answer(_ session: Session, _ index: Int) -> LineState {
        session.held.shown(session.lines[index])?.line.state ?? session.lines[index].state
    }

    private static func root(of value: Int) throws -> EngineRequest {
        EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["sqrt",\#(value)]"#), arguments: [])
    }

    /// The engine takes until the test releases it to work out √a, so the
    /// slider rests, moves on and ends before the answer comes.
    @Test func aLineThatUsesTheNameHasAnAnswerUntilTheEngineGivesTheNext() async throws {
        let result = EngineResult(.init(try SessionTests.structure("1")), check: .unchecked)
        let engine = ScriptedEngine(
            script: [
                try Self.root(of: 1): .result(result), try Self.root(of: 3): .held(.result(result)),
                try Self.root(of: 5): .held(.result(result)),
            ], curve: { $0 })
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        session.graph.resize(to: CGSize(width: 300, height: 300))
        try PlottingSessionTests.press(["a", "times", "x"], on: session)
        try PlottingSessionTests.plot(session)
        session.execute()
        try PlottingSessionTests.press(["square root", "a"], on: session)
        await session.settle()
        let first = session.lines[2].state
        #expect(
            session.held.shown(session.lines[2]) == nil
                && first == .answered(.result(result), for: try Self.root(of: 1)))
        let slider = try #require(session.sliders.first?.id)
        session.startSliding(slider)
        session.slide(to: try Self.number("3"))
        #expect(Self.answer(session, 2) == first)
        await clock.waitUntilSleeping(1)
        await clock.move(by: Session.rest)
        await engine.wait(for: .began(try Self.root(of: 3)))
        #expect(session.held.moving == nil && Self.answer(session, 2) == first)
        session.slide(to: try Self.number("5"))
        #expect(session.held.moving == slider && Self.answer(session, 2) == first)
        session.endSliding()
        await engine.wait(for: .began(try Self.root(of: 5)))
        #expect(session.held.moving == nil && Self.answer(session, 2) == first)
        await engine.release(try Self.root(of: 5))
        await session.settle()
        #expect(session.held.shown(session.lines[2]) == nil)
        #expect(session.lines[2].state == .answered(.result(result), for: try Self.root(of: 5)))
    }

    /// √a is a half at first, which is taller than its line, and the engine takes
    /// until the test releases it to give the next. Once the line shows that it
    /// waits, a fraction's room is kept for the mark.
    @Test func aLineAskedAgainIsAsTallWhileItShowsThatItWaits() async throws {
        let half = EngineResult(.init(try SessionTests.structure(#"["div",1,2]"#)), check: .unchecked)
        let engine = ScriptedEngine(script: [
            try Self.root(of: 1): .result(half), try Self.root(of: 3): .held(.result(half)),
        ])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        try PlottingSessionTests.press(["a", "defined as", "1", "execute", "square root", "a"], on: session)
        await session.settle()
        let screen = Screen(session)
        let before = try await screen.height()
        let slider = session.lines[0].id
        session.startSliding(slider)
        session.slide(to: try Self.number("3"))
        session.endSliding()
        await engine.wait(for: .began(try Self.root(of: 3)))
        #expect(session.held.shown(session.lines[1]) != nil && session.progress(of: session.lines[1]) == nil)
        #expect(try await screen.height() == before)
        await clock.move(by: LineProgress.delay)
        await WorkingSessionTests.until { session.progress(of: session.lines[1]) == .working }
        #expect(try await screen.height() == before)
        await engine.release(try Self.root(of: 3))
        await session.settle()
        #expect(session.progress(of: session.lines[1]) == nil)
        #expect(try await screen.height() == before)
    }

    @Test func anUndoOrAnEditHoldsNothing() async throws {
        let (session, slider) = try await Self.plotted()
        session.startSliding(slider)
        session.slide(to: try Self.number("3"))
        #expect(session.held.shown(session.lines[1]) != nil)
        session.undo()
        #expect(session.lines.allSatisfy { session.held.shown($0) == nil })
        session.set(slider, to: try Self.number("4"))
        #expect(session.held.moving == nil && session.held.shown(session.lines[1]) != nil)
        try PlottingSessionTests.press(["plus", "1"], on: session)
        #expect(session.lines.allSatisfy { session.held.shown($0) == nil })
    }

    /// 1 becomes 2 as the range begins there, and what the slider's line shows of
    /// 2 can be another height than what it shows of 1.
    @Test func aRangeThatMovesTheSlidersValueIsTakenInAsAnAnswerIs() async throws {
        let (session, slider) = try await Self.plotted()
        var taken: [[String]] = []
        session.takingIn = { change in
            let was = session.sliders.map(\.value.text)
            change()
            if session.sliders.map(\.value.text) != was { taken.append(session.sliders.map(\.value.text)) }
        }
        session.setRange(try SliderRange(from: "2", to: "3"), of: slider)
        #expect(taken == [["2"]] && session.sliders.map(\.value.text) == ["2"])
    }

    /// A finger held on the slider may give the value there is again.
    @Test func aValueThatIsTheOneThereIsMovesNothing() async throws {
        let (session, slider) = try await Self.plotted()
        session.startSliding(slider)
        session.slide(to: try Self.number("1"))
        #expect(session.held.moving == nil && session.lines.allSatisfy { session.held.shown($0) == nil })
        session.endSliding()
    }
}
