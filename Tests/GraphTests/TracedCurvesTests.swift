import SwiftUI
import Testing

@testable import Graph

@MainActor
struct TracedCurvesTests {
    /// One past an edge would make the graph's own element as much larger.
    @Test func theElementOfACurveIsInsideTheGraphWhereverItsPointIs() {
        let pane = CGSize(width: 380, height: 200)
        for point in [CGPoint(x: -40, y: -90), CGPoint(x: 3, y: 199), CGPoint(x: 500, y: 7), .zero] {
            let middle = TracedCurves.middle(near: point, in: pane)
            let frame = CGRect(
                x: middle.x - TracedCurves.side / 2, y: middle.y - TracedCurves.side / 2, width: TracedCurves.side,
                height: TracedCurves.side)
            #expect(CGRect(origin: .zero, size: pane).contains(frame), "\(point)")
        }
        #expect(TracedCurves.middle(near: CGPoint(x: 100, y: 90), in: pane) == CGPoint(x: 100, y: 90))
    }
}
