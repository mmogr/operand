import EngineInterface
import Plotting
import SwiftUI
import Testing

@testable import Graph

/// Labels stay on the screen beside their axis, or at the nearest edge when
/// the axis is off it, at any zoom and text size, and none is over another.
struct AxisLabelsTests {
    static func labels(
        _ across: ClosedRange<Double>, _ upward: ClosedRange<Double>, letter: Double, name: String? = nil
    ) throws -> AxisLabels {
        let window = try ProjectionTests.window(across, upward)
        return AxisLabels(Projection(window: window, size: ProjectionTests.size), name: name) {
            CGSize(width: Double($0.count) * letter, height: letter * 2)
        }
    }

    @Test(arguments: [7.0, 20.0])
    func labelsAreOnTheScreenAndApart(letter: Double) throws {
        let spans = [-10.0...10, 3...4, -4...(-3), -1e-9...3e-9, 1e12...3e12, 123_456.1...123_456.2]
        for across in spans {
            for upward in spans {
                let labels = try Self.labels(across, upward, letter: letter, name: "t").labels
                #expect(labels.count >= 3 && labels[0].text == "t", "\(across) \(upward)")
                for (index, label) in labels.enumerated() {
                    #expect(CGRect(origin: .zero, size: ProjectionTests.size).contains(label.frame))
                    #expect(!labels.dropFirst(index + 1).contains { $0.frame.intersects(label.frame) })
                }
            }
        }
    }

    /// The graph of a closed phone at the largest text size, over a slider and with
    /// none, and those of an opened one, where the text is 43 points high in place
    /// of 12: wherever its window is moved to and however far it is zoomed, each
    /// axis has two numbers, none much of the graph's height, and larger than at
    /// the usual text size.
    @Test(arguments: [(350.0, 158.0), (350, 292), (440, 330), (640, 300)])
    func inTheLargestTextEachAxisHasTwoNumbersAndNoneHidesMuchOfTheGraph(width: Double, height: Double) throws {
        let (growth, size) = (43.0 / 12, CGSize(width: width, height: height))
        for zoom in stride(from: 1.0, to: 10, by: 0.25) {
            for shift in stride(from: 0.0, to: 1, by: 0.1) {
                let (half, middle) = (10 / zoom, shift * 10)
                let tall = half * height / width
                let window = try ProjectionTests.window(middle - half...middle + half, middle - tall...middle + tall)
                let (labels, scale) = AxisLabels.fitting(Projection(window: window, size: size), growth: growth) {
                    CGSize(width: Double($0.count) * 26, height: 51)
                }
                let across = labels.labels.count { label in labels.columns.contains { abs($0 - label.frame.midX) < 1 } }
                let upward = labels.labels.count { label in labels.rows.contains { abs($0 - label.frame.midY) < 1 } }
                let origin = labels.labels.count { $0.text == "0" }
                #expect(across + origin >= 2 && upward + origin >= 2, "\(zoom) \(shift)")
                #expect(scale * 51 <= height / 8 + 0.01 || scale == 1 / growth)
                #expect(scale >= 1 / growth)
            }
        }
    }

    @Test func atTheUsualTextSizeTheLabelsAreAsTheyAre() throws {
        let projection = Projection(window: try ProjectionTests.window(-10...10, -5...5), size: ProjectionTests.size)
        let measure = { (text: String) in CGSize(width: Double(text.count) * 7, height: 14) }
        let (labels, scale) = AxisLabels.fitting(projection, growth: 1, measure: measure)
        #expect(scale == 1 && labels.labels == AxisLabels(projection, measure: measure).labels)
    }

    /// A root is on the horizontal axis and a point may be on the other: neither moves
    /// a number, nor does it as it is selected, but for a meeting, whose corners reach
    /// further and can leave a number no place. One beside an axis has it across that.
    @Test(arguments: [Set([CurvePoint.Kind.root]), [.minimum], [.intersection]])
    func noNumberIsUnderAMarkedPoint(kinds: Set<CurvePoint.Kind>) throws {
        let size = CGSize(width: 376, height: 280)
        let projection = Projection(window: try ProjectionTests.window(-10...10, -7.4...7.4), size: size)
        let measure = { (text: String) in CGSize(width: Double(text.count) * 7, height: 14) }
        let plain = AxisLabels(projection, measure: measure)
        for isSelected in [false, true] {
            for (across, height) in [(2.0, 0.0), (0, 0), (0, 4), (-6, 0), (2, -0.8), (-0.8, -0.8), (-1, 4), (4.2, -1)] {
                let place = CGPoint(x: projection.across(across) * 376, y: projection.down(height) * 280)
                let isUnder = { PointDot(kinds).covers($0, at: place, isSelected: isSelected) }
                let labels = AxisLabels(projection, isUnder: isUnder, measure: measure)
                #expect(!labels.labels.contains { isUnder($0.frame) }, "\(across) \(height)")
                if isSelected, kinds == [.intersection] { continue }
                #expect(labels.labels.map(\.text) == plain.labels.map(\.text))
                let isOnAnAxis = across == 0 || height == 0
                #expect(plain.labels.contains { isUnder($0.frame) } != isOnAnAxis, "\(across) \(height)")
                #expect((labels.labels == plain.labels) == isOnAnAxis, "\(across) \(height)")
                let moved = zip(labels.labels, plain.labels).filter { $0 != $1 }
                #expect(moved.count == (isOnAnAxis ? 0 : 1), "\(across) \(height)")
            }
        }
    }

    /// The graph of a closed phone on its side over sliders.
    @Test func inALowViewTheVerticalAxisStillHasNumbers() throws {
        let measure = { (text: String) in CGSize(width: Double(text.count) * 7, height: 14) }
        let size = CGSize(width: 545, height: 75)
        let projection = Projection(window: try ProjectionTests.window(-17.5...17.5, 0.3...5.1), size: size)
        #expect(AxisLabels(projection, measure: measure).isBare)
        let labels = AxisLabels.fitting(projection, growth: 1, measure: measure).labels
        #expect(labels.rows.count >= 2 && labels.labels.contains { $0.text == "4" })
    }

    @Test func labelsAreAtTheEdgeNearestAnAxisThatIsOffTheScreen() throws {
        let below = try Self.labels(-10...10, 3...13, letter: 7)
        #expect(below.horizontalAxis == nil && below.verticalAxis == 200)
        #expect(below.labels.first { $0.text == "4" }?.frame.maxY == 196)
        let left = try Self.labels(3...23, -5...5, letter: 7)
        #expect(left.verticalAxis == nil && left.labels.first { $0.text == "2" }?.frame.minX == 4)
    }
}
