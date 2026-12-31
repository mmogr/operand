import Plotting
import SwiftUI
import Testing

@testable import Graph

/// The graph as it is drawn in three windows: the starting one, one with
/// both axes off the screen, and one a hundred times as wide, each read
/// back at places the curves, the axes and the ground are known to be.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphSnapshotTests {
    static let size = CGSize(width: 390, height: 300)

    /// x²/4 − 3 in the first style, and 1/x in the second.
    static func model() -> GraphModel {
        let model = GraphModel { _, id in
            { points in points.map { id == 1 ? $0 * $0 / 4 - 3 : $0 == 0 ? nil : 1 / $0 } }
        }
        model.resize(to: size)
        model.show(
            (1...2).map { id in
                PlottedCurve(
                    id: id, style: CurveStyle(slot: id - 1), line: .empty,
                    height: .init(.name(GraphModel.usualName), over: GraphModel.usualName))
            })
        return model
    }

    static func pixels(_ model: GraphModel) throws -> Pixels {
        let view = GraphView(model).frame(width: size.width, height: size.height).environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        return try #require(Pixels(image, scale: 2))
    }

    static func point(_ model: GraphModel, _ across: Double, _ height: Double) -> CGPoint {
        let projection = Projection(window: model.window, size: size)
        return CGPoint(x: projection.across(across) * size.width, y: projection.down(height) * size.height)
    }

    @Test func theStartingWindow() async throws {
        let model = Self.model()
        await model.settle()
        #expect(GraphView.spoken(model) == "x from minus 10 to 10, y from minus 7.7 to 7.7. 2 curves.")
        let pixels = try Self.pixels(model)
        for across in [-5.0, -3, 3, 5] {
            let place = Self.point(model, across, across * across / 4 - 3)
            #expect(pixels.isAmber(near: place), "\(across)")
        }
        #expect(pixels.hasBlue(in: CGRect(origin: Self.point(model, 0.2, 4), size: CGSize(width: 10, height: 30))))
        #expect(pixels.hasBlue(in: CGRect(origin: Self.point(model, -0.6, -3), size: CGSize(width: 10, height: 30))))
        // Between the two sides of the pole only the axes are drawn.
        #expect(!pixels.hasBlue(in: CGRect(origin: Self.point(model, -0.09, 7), size: CGSize(width: 3, height: 260))))
        #expect(pixels.isGrey(near: Self.point(model, 0, 7.1)) && pixels.isGrey(near: Self.point(model, 7.1, 0)))
        #expect(!pixels.isGrey(near: Self.point(model, 7.1, 4.9)))
    }

    /// A level curve at 2 passes through that number beside the y axis. It is
    /// drawn between the number and the axis, where only the number's backing
    /// could hide it, and the number is over it with a dark edge.
    @Test func aCurveIsWholeWhereItPassesThroughANumberAndTheNumberIsRead() async throws {
        let model = GraphModel { _, _ in { points in points.map { _ in 2 } } }
        model.resize(to: Self.size)
        let height = PlottedCurve.Height(.name(GraphModel.usualName), over: GraphModel.usualName)
        model.show([PlottedCurve(id: 1, style: CurveStyle(slot: 0), line: .empty, height: height)])
        await model.settle()
        let pixels = try Self.pixels(model)
        let row = Self.point(model, 0, 2)
        #expect(pixels.isAmber(near: CGPoint(x: row.x - 3, y: row.y)))
        let number = CGRect(x: row.x - 17.5, y: row.y - 0.5, width: 7, height: 1)
        #expect(pixels.hasText(in: number) && pixels.hasGround(in: number))
    }

    @Test func aWindowWithBothAxesOffTheScreen() async throws {
        let model = Self.model()
        model.zoom(by: 10, about: Self.point(model, 5, 3.25))
        await model.settle()
        #expect(model.window.across.lowerBound > 0 && model.window.upward.lowerBound > 0)
        let pixels = try Self.pixels(model)
        for across in [4.7, 5.0, 5.1] {
            #expect(pixels.isAmber(near: Self.point(model, across, across * across / 4 - 3)), "\(across)")
        }
        // The labels are along the bottom and the left.
        #expect(pixels.hasText(in: CGRect(x: 40, y: 275, width: 340, height: 24)))
        #expect(pixels.hasText(in: CGRect(x: 0, y: 20, width: 40, height: 240)))
    }

    @Test func aWindowAHundredTimesAsWide() async throws {
        let model = Self.model()
        model.zoom(by: 0.01)
        await model.settle()
        let pixels = try Self.pixels(model)
        #expect(pixels.isAmber(near: Self.point(model, 40, 397)) && pixels.isAmber(near: Self.point(model, -60, 897)))
        #expect(!pixels.isAmber(near: Self.point(model, 500, 397)))
    }

    /// While a sampler has not answered, a drag has moved what is drawn.
    @Test func aDragMovesWhatIsDrawnBeforeItIsSampledAgain() async throws {
        let sampler = GatedSampler()
        let model = GraphModelTests.model([GraphModelTests.curve()], by: sampler)
        model.resize(to: Self.size)
        await sampler.open()
        await model.settle()
        let drawn = try #require(GraphModelTests.height(model))
        #expect(try Self.pixels(model).isAmber(near: Self.point(model, 5, drawn)))
        model.pan(by: CGSize(width: 0, height: 50))
        #expect(GraphModelTests.height(model) == drawn)
        #expect(try Self.pixels(model).isAmber(near: Self.point(model, 5, drawn)))
        await model.settle()
    }
}
