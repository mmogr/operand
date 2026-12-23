import Plotting
import SwiftUI
import Testing

@testable import Graph

/// The traced point and its readout as they are drawn: on the curve near the
/// graph's edge, and with no point in a gap.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct TraceReadoutTests {
    private typealias Snapshot = GraphSnapshotTests

    private static let all = CGRect(origin: .zero, size: Snapshot.size)

    @Test func thePointIsOnTheCurveAndTheReadoutIsInTheGraphAtItsEdge() async throws {
        let model = Snapshot.model()
        await model.settle()
        // Where only the point is as wide as this, square to the curve.
        let place = Snapshot.point(model, 5, 3.25)
        let beside = CGPoint(x: place.x + 4.6, y: place.y + 1.9)
        let before = try Snapshot.pixels(model)
        #expect(!before.isAmber(near: beside) && !before.hasWhite(in: Self.all))
        model.trace(from: place)
        #expect(model.trace?.across.text == "5")
        #expect(try Snapshot.pixels(model).isAmber(near: beside))
        // The curve is far above the graph at its edge, and the finger is not.
        model.trace(to: CGPoint(x: Snapshot.size.width - 4, y: 40))
        let trace = try #require(model.trace)
        #expect(trace.across.value > 9.5 && model.place(of: trace)?.y ?? 0 < 0)
        await model.reader.settle()
        let after = try Snapshot.pixels(model)
        #expect(after.hasWhite(in: CGRect(x: 100, y: 0, width: 250, height: 80)))
        #expect(!after.hasWhite(in: CGRect(x: 356, y: 0, width: 34, height: 300)))
    }

    @Test func inAGapThereAreWordsAndNoPoint() async throws {
        let model = Snapshot.model()
        await model.settle()
        model.trace(from: Snapshot.point(model, 0.5, 2))
        #expect(model.trace?.curve.id == 2)
        model.trace(to: Snapshot.point(model, 0, -5))
        let trace = try #require(model.trace)
        #expect(trace.across.text == "0" && model.place(of: trace) == nil)
        #expect(try Snapshot.pixels(model).hasWhite(in: Self.all))
    }
}
