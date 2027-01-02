import SwiftUI
import Testing

@testable import AppUI
@testable import Graph
@testable import Worksheet

/// The legend beneath the graph says which curve is which line.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphLegendTests {
    /// `x × x`, `7`, `2 − x` and `x < y`, all but the second plotted.
    private static func plotted() async throws -> Session {
        let session = try PlottingSessionTests.typed(["x", "times", "x"])
        try PlottingSessionTests.plot(session)
        try PlottingSessionTests.press(["execute", "7", "execute", "2", "minus", "x"], on: session)
        try PlottingSessionTests.plot(session)
        try PlottingSessionTests.press(["execute", "x", "is less than", "y"], on: session)
        try PlottingSessionTests.plot(session)
        await session.settle()
        await session.graph.settle()
        return session
    }

    @Test func eachCurveIsOnceInItWithTheMarkItsLineHas() async throws {
        let session = try await Self.plotted()
        let entries = GraphLegend.entries(session)
        #expect(entries.map(\.id) == [0, 2, 3].map { session.lines[$0].id.value })
        #expect(entries.map(\.mark.style) == (0..<3).map(CurveStyle.init(slot:)))
        #expect(entries.map(\.mark.comparison) == [nil, nil, .less] && entries.allSatisfy(\.mark.isDrawn))
        #expect(entries.first?.label == "Legend, Curve, amber, solid")
        #expect(entries.last?.label.hasPrefix("Legend, Region, ") == true)
        #expect(entries.map(\.spoken) == entries.map { $0.line.expression.spokenForm() })
    }

    /// The derivative of a line is typed as the line is, so its entry says
    /// first what made it.
    @Test func aLineABadgeMadeSaysWhichBadge() throws {
        let session = try PlottingSessionTests.typed(["x", "times", "x"])
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Differentiate by x" }))
        let line = try #require(session.lines.first { $0.origin != nil })
        let entry = GraphLegend.Entry(
            id: 1, line: line, typed: line.expression, mark: CurveMark(CurveStyle(slot: 0), isDrawn: true))
        #expect(entry.spoken == "Differentiate by x, \(line.expression.spokenForm())")
    }

    @Test func aCurveTakenAwayLeavesItAndWithNoneItTakesNoRoom() async throws {
        let session = try await Self.plotted()
        /// How tall the legend is with a row of 10 beneath, as nothing at all
        /// has no picture.
        func height() throws -> Int {
            let legend = VStack(spacing: 0) {
                GraphLegend(session: session).fixedSize(horizontal: false, vertical: true)
                Color.red.frame(height: 10)
            }
            return try #require(ImageRenderer(content: legend.frame(width: 300)).cgImage).height
        }
        #expect(try height() > 10 + 16)
        let marked = session.lines.filter { $0.plot != nil }
        session.unplot(marked[1].id)
        #expect(GraphLegend.entries(session).map(\.id) == [marked[0].id.value, marked[2].id.value])
        session.unplot(marked[0].id)
        session.unplot(marked[2].id)
        #expect(GraphLegend.entries(session).isEmpty)
        #expect(try height() == 10)
    }
}
