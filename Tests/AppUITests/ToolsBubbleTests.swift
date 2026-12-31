import ExpressionCore
import SwiftUI
import Testing
import Worksheet

@testable import AppUI

/// What the bubble beside the edited line holds, and where it goes.
@MainActor
struct ToolsBubbleTests {
    private static func tools(_ session: Session) -> [LineTool] { session.tools(plot: {}, showExample: { _ in }) }

    @Test func aLineSelectedHasPlotTheOperationsThePathAndDeleteInThatOrder() throws {
        let session = try SessionTests.typed(["x", "minus", "1"])
        #expect(Self.tools(session).isEmpty)
        session.openTools()
        let tools = Self.tools(session)
        #expect(tools.first?.text == "Plot" && tools.last?.kind == .delete)
        #expect(tools.map(\.text).dropFirst().starts(with: session.offers.map(\.badge)))
        #expect(tools.suffix(3).map(\.text) == ["number", "line", "Delete"])
        #expect(tools.dropLast().last?.kind == .level(isSelected: true))
        // Those with an example of their own, which a long press shows.
        #expect(tools.filter { $0.hold != nil }.count == session.offers.count + 1)
        tools.first { $0.text == "number" }?.action()
        #expect(session.editor.selection == Selection(slot: .root, range: 2..<3))
        #expect(!Self.tools(session).contains { $0.kind == .delete })
        try #require(tools.last).action()
        #expect(session.editor.tree.root.nodes.isEmpty)
    }

    /// Solve for an equation, but Plot for `y = …`, as for any function of x, and
    /// Approximate for a number.
    @Test func theLikeliestToolComesFirst() throws {
        for (keys, first) in [
            (["x", "power", "2", "next slot", "equals", "4"], "Solve for x"), (["y", "equals", "2", "x"], "Plot"),
            (["2", "x"], "Plot"), (["1", "plus", "1"], "Approximate"),
        ] {
            let session = try SessionTests.typed(keys)
            try SessionTests.selectAll(session)
            #expect(Self.tools(session).first?.text == first)
            #expect(session.offersPlot == (first != "Approximate"))
        }
    }

    @Test func aSlotsSuggestionsComeByThemselvesAndAMatrixsEditsWhenAskedForWithTheWholeLineLast() throws {
        let integral = try SessionTests.typed(["definite integral"])
        #expect(Self.tools(integral).map(\.name) == ["0", "1", "infinity"])
        Self.tools(integral).first?.action()
        #expect(Self.tools(integral).isEmpty)
        let matrix = try SessionTests.typed(["matrix"])
        #expect(Self.tools(matrix).isEmpty)
        matrix.openTools()
        #expect(
            Self.tools(matrix).map(\.text) == ["Add row", "Add column", "Remove row", "Remove column", "Select line"])
        Self.tools(matrix).first?.action()
        #expect(matrix.lines[0].expression.spokenForm().hasPrefix("the 3 by 2 matrix"))
        try #require(Self.tools(matrix).last).action()
        #expect(matrix.offersDelete)
    }

    /// An equation of numbers is offered nothing either, and has no sentence:
    /// its bubble has the path and Delete alone.
    @Test func anInequalitySelectedWholeHasItsSentenceDrawn() throws {
        func picture(of keys: [String]) throws -> Data {
            let session = try SessionTests.typed(keys)
            try SessionTests.selectAll(session)
            let tools = Self.tools(session)
            #expect(session.offers.isEmpty && !session.offersPlot)
            #expect(tools.filter { $0.kind != .reason }.map(\.text) == ["number", "line", "Delete"])
            let host = NSHostingView(rootView: ToolsBubble(tools: tools, height: 44).frame(width: 600, height: 44))
            host.frame = CGRect(x: 0, y: 0, width: 600, height: 44)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return try #require(bitmap.tiffRepresentation)
        }
        let equation = try picture(of: ["1", "equals", "2"])
        #expect(try equation == picture(of: ["3", "equals", "4"]))
        #expect(try equation != picture(of: ["1", "is less than", "2"]))
    }

    /// Where a bubble 44 points tall goes beside a row 300 wide, from the top of
    /// lines `room` tall, as is where the row begins. It has 4 points between it
    /// and the row.
    private static func place(
        rowAt row: Double, tall: Double = 40, room: Double = 300, fold: CGRect? = nil
    ) -> (top: Double, width: Double)? {
        let folds = [fold].compactMap { $0?.offsetBy(dx: 0, dy: -row) }
        return BubblePlace(
            beside: CGSize(width: 300, height: tall), in: -row...room - row, folds: folds, height: 44
        ).map { ($0.down + row, $0.width) }
    }

    @Test func theBubbleIsAboveItsLineWhereThereIsRoomAndOtherwiseBeneath() {
        for (row, top) in [(260.0, 212.0), (48, 0), (47, 91), (0, 44), (-39, 5), (290, 242)] {
            #expect(Self.place(rowAt: row)?.top == top, "\(row)")
        }
        // None of the row is on screen.
        #expect(Self.place(rowAt: -40) == nil && Self.place(rowAt: 300) == nil)
        // Room on neither side: over the row's foot, or its top where there is
        // more room above.
        #expect(Self.place(rowAt: 0, tall: 280)?.top == 256 && Self.place(rowAt: 40, tall: 255)?.top == 0)
        #expect(Self.place(rowAt: 0, room: 30)?.top == 0)
    }

    /// The lines on the bubble's side make way for all of it. Where the line before
    /// the row would then be cut off at the top, the bubble is beneath if it can be.
    @Test func theLinesOnTheBubblesSideGiveWayAndTheLineBeforeItIsInViewWhereItCanBe() {
        func place(rowAt row: Double, after before: Double, room: Double = 300) -> BubblePlace? {
            BubblePlace(
                beside: CGSize(width: 300, height: 40), after: before, in: -row...room - row, folds: [], height: 44)
        }
        #expect(place(rowAt: 100, after: 52).map { [$0.down, $0.givenWay] } == [-48, -48])
        #expect(place(rowAt: 100, after: 53).map { [$0.down, $0.givenWay] } == [44, 48])
        #expect(place(rowAt: 100, after: 53, room: 180).map { [$0.down, $0.givenWay] } == [-48, -48])
        // Beneath, with room for less than two bubbles more, the lines there stay in view.
        #expect(place(rowAt: 0, after: 0, room: 176).map { [$0.down, $0.givenWay] } == [44, 48])
        #expect(place(rowAt: 0, after: 0, room: 175).map { [$0.down, $0.givenWay] } == [44, 0])
        // Over the row there is nothing to make way for.
        #expect(place(rowAt: 20, after: 53, room: 80)?.givenWay == 0)
    }

    /// Which lines are above the edited one, and that a section beneath it is beneath
    /// it with its divider.
    @Test func theLinesAboveTheEditedOneAreThoseBeforeItInEverySection() throws {
        let session = try SessionTests.typed(["1", "execute", "2", "execute", "section divider", "3", "execute", "4"])
        try #require(session.lines.count == 4 && session.history.present.sections.count == 2)
        let (first, second) = (session.history.present.sections[0], session.history.present.sections[1])
        let ids = session.lines.map(\.id)
        func above(_ line: LineID) -> [Set<LineID>?] {
            [first, second].map { session.history.present.linesAbove(line, in: $0) }
        }
        #expect(above(ids[3]) == [Set(ids[0...1]), [ids[2]]])
        #expect(above(ids[1]) == [[ids[0]], nil])
    }

    /// Of the row in the test above that has more room above it, 255 points tall
    /// from 40: maths with its answer beneath it is in sight, and so is maths at
    /// the foot, under the name of an operation.
    @Test func whereThereIsRoomOnNeitherSideTheBubbleIsOverTheAnswerAndNotTheMaths() {
        func top(_ maths: ClosedRange<Double>) -> Double? {
            BubblePlace(
                beside: CGSize(width: 300, height: 255), maths: maths, in: -40...260, folds: [], height: 44
            ).map { $0.down + 40 }
        }
        #expect(top(0...90) == 256 && top(160...255) == 0)
        // Over some of it either way, the end that hides less, or as with none.
        #expect(top(0...225) == 0 && top(2...255) == 0 && top(20...80) == 0)
    }

    /// The first row of a brace that fills the lines' space and the last, with a gap
    /// about each. With the caret in one between them, or none, the maths alone counts.
    @Test func overALineThatFillsTheSpaceTheBubbleIsNotOverTheCaretsRow() {
        func top(_ caret: ClosedRange<Double>?) -> Double? {
            BubblePlace(
                beside: CGSize(width: 300, height: 500), maths: 0...330, caret: caret, in: -40...260, folds: [],
                height: 44
            ).map { $0.down + 40 }
        }
        #expect(top(5...30) == 256 && top(7...30) == 256 && top(8...30) == 0)
        #expect(top(225...250) == 0 && top(100...130) == 0 && top(nil) == 0)
    }

    /// A phone opened upright has the fold across the lines, and one on its side
    /// has it from their top to their foot.
    @Test func theBubbleIsNeverOnTheFold() throws {
        let level = CGRect(x: 0, y: 120, width: 300, height: 40)
        for row in stride(from: -35.0, to: 300, by: 1) {
            for tall in [36.0, 40, 90, 140] {
                let place = try #require(Self.place(rowAt: row, tall: tall, fold: level))
                #expect(place.top + 44 <= 120 || place.top >= 160, "\(row) \(tall)")
                #expect(place.top + 44 <= row || place.top >= row + tall, "\(row) \(tall)")
                #expect(place.top >= 0 && place.top + 44 <= 300 && place.width == 300)
            }
        }
        let upright = CGRect(x: 180, y: 0, width: 40, height: 300)
        let place = try #require(Self.place(rowAt: 100, fold: upright))
        #expect(place.top == 52 && place.width == 180)
        // One that ends where the lines begin, as beside the graph, takes nothing.
        #expect(Self.place(rowAt: 100, fold: upright.offsetBy(dx: -220, dy: 0))?.width == 300)
    }

    /// The bubble takes no room: a row is as tall with it as without.
    @Test func theRowIsAsTallWithTheBubbleAsWithout() throws {
        let session = try SessionTests.typed(["x", "minus", "1"])
        session.openTools()
        for tools in [[], Self.tools(session)] {
            let row = Color.red.frame(width: 300, height: 40).modifier(BesideLine(tools: tools))
            #expect(ImageRenderer(content: row).cgImage?.height == 40)
        }
    }
}
