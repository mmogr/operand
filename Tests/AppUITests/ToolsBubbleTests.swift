import ExpressionCore
import SwiftUI
import Testing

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
