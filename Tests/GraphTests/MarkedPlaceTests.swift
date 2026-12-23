import EngineInterface
import ExpressionCore
import SwiftUI
import Testing

@testable import Graph
@testable import Plotting

/// Points shown to be at one place are one dot with one label, and points that
/// only look to be are not.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct MarkedPlaceTests {
    private static func exact(_ whole: String) -> EngineResult {
        EngineResult(.init(.whole(WholeNumber(digits: whole)!)), check: .symbolic)
    }

    /// 0.000…01, a decimal that is not said to be exact, drawn where 0 is.
    private static func nearly(_ digits: String) -> EngineResult {
        EngineResult(.init(.decimal(WholeNumber(digits: digits)!, scale: 40), isApproximate: true), check: .numeric)
    }

    private static func origin(_ kinds: Set<CurvePoint.Kind>, on curves: [Int]) -> GraphPoint {
        MadePoints.made(
            kinds, across: exact("0"), height: exact("0"), at: .init(across: 0, height: 0), on: curves)
    }

    private static func model(_ points: [GraphPoint]) async -> GraphModel {
        let model = await TracingTests().model()
        model.take { marks in marks = Dictionary(grouping: points, by: \.curves) }
        return model
    }

    /// x² and x.
    @Test func aRootOfTwoCurvesThatIsAMinimumAndWhereTheyMeetIsOnePlace() async throws {
        let points = [
            Self.origin([.root, .minimum], on: [0]), Self.origin([.root], on: [1]),
            Self.origin([.intersection], on: [0, 1]),
        ]
        let model = await Self.model(points)
        let dot = try #require(model.dots.first)
        #expect(model.dots.count == 1 && Set(dot.points) == Set(points))
        #expect(dot.title == "Root, minimum and intersection")
        #expect(PointDot(dot.kinds).shape == .square)
        #expect(model.curves(at: dot).map(\.id) == [0, 1])
        #expect(model.curves(at: dot).map(\.words) == ["Root and minimum", "Root"])
        #expect(model.spots.map(\.places.count) == [1])
        // A second tap there stays, as nothing else is there.
        model.tap(at: CGPoint(x: 400, y: 200))
        let selection = model.selection
        model.tap(at: CGPoint(x: 400, y: 200))
        #expect(model.selectedPlace == dot && model.selection == selection)
    }

    /// x², −x² and x³, as their points come.
    @Test func threeCurvesThroughOnePlaceAreEachSaidWithWhatItIsOfThem() {
        let points = [
            Self.origin([.root, .minimum], on: [0]), Self.origin([.root, .maximum], on: [1]),
            Self.origin([.root], on: [2]), Self.origin([.intersection], on: [0, 1]),
            Self.origin([.intersection], on: [0, 2]), Self.origin([.intersection], on: [1, 2]),
        ]
        let places = MarkedPlace.places(of: points)
        #expect(places.count == 1 && places[0].curves == [0, 1, 2])
        #expect((0...2).map(places[0].words) == ["Root and minimum", "Root and maximum", "Root"])
        #expect(places[0].title == "Root, minimum, maximum and intersection")
    }

    /// |x| and x, which are one line from 0 on and so are said to meet nowhere.
    @Test func aPlaceWhereNoMeetingIsKnownIsARoots() {
        let places = MarkedPlace.places(of: [Self.origin([.root, .minimum], on: [0]), Self.origin([.root], on: [1])])
        #expect(places.count == 1 && PointDot(places[0].kinds).shape == .disc)
        #expect(places[0].words(of: 1) == "Root")
    }

    @Test func pointsWhoseDecimalsOnlyLookTheSameAreTwoPlacesWithOneDotThatTapsGoRound() async throws {
        let place = Curve.Point(across: 0, height: 0)
        let (one, two) = (
            MadePoints.made([.root], across: Self.nearly("1"), height: Self.exact("0"), at: place, on: [0]),
            MadePoints.made([.root], across: Self.nearly("1"), height: Self.exact("0"), at: place, on: [1])
        )
        let model = await Self.model([one, two])
        #expect(model.dots.count == 1 && model.spots.map(\.places.count) == [2])
        let middle = CGPoint(x: 400, y: 200)
        var tapped: [GraphPoint?] = []
        for _ in 0..<3 {
            model.tap(at: middle)
            tapped.append(model.selected)
        }
        #expect(tapped == [one, two, one])
    }

    /// Neither has an exact form at first. The label is told apart by
    /// `selection`, so it is the same one after.
    @Test func placesShownLaterToBeOneJoinAndTheOneSelectedStaysSelected() async throws {
        let place = Curve.Point(across: 2.0.squareRoot(), height: 0)
        func found(_ isExact: Bool, on curves: [Int]) throws -> GraphPoint {
            let marked = MarkedPoint(MadePoints.found([.root]), on: curves.map { .init($0) }, at: place)
            let solved = isExact ? marked.solved(as: MadePoints.found([.root], isExact: true), .roots) : marked
            return GraphPoint(try #require(solved), on: curves, over: Name("x")!, isApproximate: false)
        }
        let model = await Self.model([try found(false, on: [0]), try found(false, on: [1])])
        #expect(model.places.count == 2)
        let second = model.places[1].id
        model.select(second)
        let exact = [try found(true, on: [0]), try found(true, on: [1])]
        model.take { $0[[1]] = [exact[1]] }
        #expect(model.places.count == 2 && model.selection == second)
        model.take { $0[[0]] = [exact[0]] }
        #expect(model.places.count == 1 && model.selection == second)
        #expect(model.selectedPlace?.points.count == 2)
    }

    /// A height that is not known is not shown to be another's.
    @Test func aPointOfNoKnownHeightIsAPlaceOfItsOwn() {
        #expect(MarkedPlace.places(of: [MadePoints.minimum, MadePoints.unknown]).count == 2)
    }
}
