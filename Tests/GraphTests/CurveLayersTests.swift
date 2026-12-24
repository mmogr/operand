import Plotting
import SwiftUI
import Testing

@testable import Graph

/// Two curves that are the same are drawn so that both their colours show.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct CurveLayersTests {
    /// Curves in these styles, each of the height x²/4 − 3, each two of them
    /// shown to be the same.
    private static func model(_ slots: [Int], areShown: Bool = true) async -> GraphModel {
        let model = GraphModel { _, _ in { points in points.map { $0 * $0 / 4 - 3 } } }
        model.resize(to: GraphSnapshotTests.size)
        model.show(
            slots.map {
                PlottedCurve(
                    id: $0, style: CurveStyle(slot: $0), line: .empty,
                    height: .init(.name(GraphModel.usualName), over: GraphModel.usualName))
            })
        await model.settle()
        for (index, one) in slots.enumerated() where areShown {
            for other in slots.dropFirst(index + 1) { model.liken([one, other], along: [-9..<9]) }
        }
        return model
    }

    /// Whether `isIn` finds its colour along the curve, clear of the axes.
    private static func shows(_ model: GraphModel, _ isIn: (CGRect) -> Bool) -> Bool {
        stride(from: 4.0, through: 6, by: 0.02).contains { across in
            let place = GraphSnapshotTests.point(model, across, across * across / 4 - 3)
            return isIn(CGRect(x: place.x - 0.5, y: place.y - 0.5, width: 1, height: 1))
        }
    }

    @Test func aDashedCurveShowsOverASolidOneWhicheverIsFirstAndBeforeTheyAreShownToBeTheSame() async throws {
        for slots in [[0, 1], [1, 0]] {
            for areShown in [true, false] {
                let model = await Self.model(slots, areShown: areShown)
                let pixels = try GraphSnapshotTests.pixels(model)
                #expect(Self.shows(model, pixels.hasBlue), "\(slots)")
                #expect(Self.shows(model) { pixels.isAmber(near: CGPoint(x: $0.midX, y: $0.midY)) }, "\(slots)")
            }
        }
    }

    /// The first and the fifth are solid, and the second and the sixth dashed.
    @Test func bothShowWhereTheirDashIsTheSame() async throws {
        for slots in [[0, 4], [4, 0]] {
            let model = await Self.model(slots)
            let pixels = try GraphSnapshotTests.pixels(model)
            #expect(Self.shows(model, pixels.hasViolet), "\(slots)")
            #expect(Self.shows(model) { pixels.isAmber(near: CGPoint(x: $0.midX, y: $0.midY)) }, "\(slots)")
        }
        for slots in [[1, 5], [5, 1]] {
            let model = await Self.model(slots)
            let pixels = try GraphSnapshotTests.pixels(model)
            #expect(Self.shows(model, pixels.hasBlue) && Self.shows(model, pixels.hasPink), "\(slots)")
        }
    }

    /// A curve on its own, or beside others that are not the same, has the line
    /// its mark in the worksheet shows.
    @Test func aCurveUnlikeTheOthersHasTheLineOfItsStyle() async {
        let model = await Self.model([0, 4, 1, 5], areShown: false)
        #expect(model.layers.map(\.curve.id) == [0, 4, 1, 5])
        #expect(model.layers.allSatisfy { $0.stroke == $0.curve.style.stroke })
    }

    /// Along any 200 points of the line, each of three that are the same and
    /// have the same dash is the uppermost somewhere.
    @Test(arguments: [[0, 4, 8], [1, 5, 9], [2, 6, 10], [3, 7, 11]])
    func eachOfThreeWithTheSameDashIsSeen(slots: [Int]) async {
        let layers = await Self.model(slots).layers
        let seen = stride(from: 0.25, to: 200, by: 0.5).compactMap { along in
            layers.last { layer in
                let dash = layer.stroke.dash
                guard !dash.isEmpty else { return true }
                var left = (along + layer.stroke.dashPhase).truncatingRemainder(dividingBy: dash.reduce(0, +))
                return dash.firstIndex { length in
                    left -= length
                    return left < 0
                }?.isMultiple(of: 2) == true
            }?.curve.id
        }
        #expect(Set(seen) == Set(slots))
    }
}
