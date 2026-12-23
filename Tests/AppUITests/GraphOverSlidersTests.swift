import SwiftUI
import Testing

@testable import AppUI

/// The sliders have the room they need beneath the graph, and never so much
/// that the curve is out of sight.
@MainActor struct GraphOverSlidersTests {
    /// The height of the graph in 100 over `rows` sliders, each `row` points
    /// tall.
    private static func graphHeight(over rows: Int, _ row: Double) throws -> Int {
        let view = GraphOverSliders(rows: rows) {
            Color.blue
            if rows > 0 { Color.red.frame(minHeight: 0, idealHeight: Double(rows) * row) }
        }
        let image = try #require(ImageRenderer(content: view.frame(width: 100, height: 100)).cgImage)
        return try (0..<100).filter { try ScreenLayoutTests.pane(in: image, across: 50, down: $0) == "graph" }.count
    }

    @Test func theSlidersTakeWhatTheyNeedUpToTheirShareAndTheGraphHasTheRest() throws {
        for (rows, row, graph) in [(0, 0.0, 100), (1, 15, 85), (4, 10, 60), (5, 12, 58), (5, 20, 50), (2, 45, 60)] {
            #expect(try Self.graphHeight(over: rows, row) == graph, "\(rows) rows of \(row)")
        }
    }

    /// Where all of them do not fit, the last to show is cut off part way
    /// down, so it is seen that there are more.
    @Test func whereRowsAreHiddenHalfOfOneShows() {
        for height in stride(from: 130.0, to: 700, by: 7) {
            for rows in 1...12 {
                let needed = Double(rows) * 44
                let shown = GraphOverSliders.slidersHeight(needed: needed, rows: rows, in: height)
                #expect(shown <= height * GraphOverSliders.mostShare, "\(rows) in \(height)")
                #expect(shown == needed || abs((shown / 44).truncatingRemainder(dividingBy: 1) - 0.5) < 0.001)
            }
        }
    }
}
