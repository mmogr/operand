import SwiftUI
import Testing

@testable import AppUI

/// The sliders have the room they need beneath the graph, and never so much
/// that the curve is out of sight.
@MainActor struct GraphOverSlidersTests {
    /// The height of the graph in `height` over a legend that needs `legend` points
    /// and `rows` sliders, each `row` points tall.
    private static func graphHeight(
        over rows: Int, _ row: Double, legend: Double = 0, in height: Double = 100
    ) throws -> Int {
        let view = GraphOverSliders(rows: rows) {
            Color.blue
            Color.green.frame(minHeight: 0, idealHeight: legend)
            if rows > 0 { Color.red.frame(minHeight: 0, idealHeight: Double(rows) * row) }
        }
        let image = try #require(ImageRenderer(content: view.frame(width: 100, height: height)).cgImage)
        return try (0..<Int(height)).filter { try ScreenLayoutTests.pane(in: image, across: 50, down: $0) == "graph" }
            .count
    }

    @Test func theSlidersTakeWhatTheyNeedUpToTheirShareAndTheGraphHasTheRest() throws {
        for (rows, row, graph) in [(0, 0.0, 100), (1, 15, 85), (4, 10, 60), (5, 12, 58), (5, 20, 50), (2, 45, 40)] {
            #expect(try Self.graphHeight(over: rows, row) == graph, "\(rows) rows of \(row)")
        }
    }

    /// All of it, or none where the graph would have less than two fifths, or
    /// than 140 points: the graph and the sliders are then as they are with no
    /// legend.
    @Test func theLegendTakesWhatItNeedsUnlessTheGraphWouldHaveTooLittle() throws {
        for (height, legend, rows, graph) in [
            (400.0, 30.0, 0, 370), (400, 30, 3, 238), (400, 100, 3, 168), (400, 109, 3, 268), (200, 60, 0, 140),
            (200, 61, 0, 200), (200, 16, 1, 140), (200, 17, 1, 156),
        ] {
            let drawn = try Self.graphHeight(over: rows, 44, legend: legend, in: height)
            #expect(drawn == graph, "\(legend) over \(rows) in \(height)")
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

    /// At the largest text size a row is much of the height, and exactly one of them
    /// would look like all there are.
    @Test func whereRowsAreTallTheFirstNeverLooksLikeTheOnlyOne() {
        for height in stride(from: 200.0, to: 420, by: 7) {
            for row in stride(from: 44.0, to: 260, by: 3) {
                for rows in 2...5 where row * Double(rows) > height * GraphOverSliders.slidersShare {
                    let shown = GraphOverSliders.slidersHeight(needed: row * Double(rows), rows: rows, in: height)
                    let part = (shown / row).truncatingRemainder(dividingBy: 1)
                    #expect(shown <= height * GraphOverSliders.mostShareForPart + 0.001, "\(row) in \(height)")
                    #expect(shown == row * Double(rows) || 0.29...0.71 ~= part, "\(row) in \(height): \(shown / row)")
                }
            }
        }
    }
}
