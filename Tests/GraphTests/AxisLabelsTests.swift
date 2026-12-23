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

    @Test func labelsAreAtTheEdgeNearestAnAxisThatIsOffTheScreen() throws {
        let below = try Self.labels(-10...10, 3...13, letter: 7)
        #expect(below.horizontalAxis == nil && below.verticalAxis == 200)
        #expect(below.labels.first { $0.text == "4" }?.frame.maxY == 196)
        let left = try Self.labels(3...23, -5...5, letter: 7)
        #expect(left.verticalAxis == nil && left.labels.first { $0.text == "2" }?.frame.minX == 4)
    }
}
