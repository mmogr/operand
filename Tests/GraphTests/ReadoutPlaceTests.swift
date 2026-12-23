import SwiftUI
import Testing

@testable import Graph

/// What is said of a traced point is never under the finger nor past the
/// graph's edges, and is off the point where there is room.
struct ReadoutPlaceTests {
    private struct Placed {
        let frame: CGRect
        let finger: CGPoint
        let point: CGPoint
    }

    /// Where a readout of the size goes for a finger and a point at every
    /// tenth place of a pane, each with the other above or below it.
    private static func placed(_ size: CGSize, in pane: CGSize) -> [Placed] {
        stride(from: 0, through: pane.width, by: 10).flatMap { across in
            stride(from: 0, through: pane.height, by: 10).map { down in
                let (finger, point) = (CGPoint(x: across, y: down), CGPoint(x: across, y: pane.height - down))
                return Placed(
                    frame: ReadoutPlace.frame(of: size, finger: finger, point: point, in: pane), finger: finger,
                    point: point)
            }
        }
    }

    @Test func itIsInTheViewAndClearOfTheFingerAndThePoint() {
        for pane in [
            CGSize(width: 390, height: 300), CGSize(width: 340, height: 190), CGSize(width: 700, height: 500),
        ] {
            for size in [CGSize(width: 160, height: 52), CGSize(width: 90, height: 50)] {
                for one in Self.placed(size, in: pane) {
                    let (frame, finger) = (one.frame, one.finger)
                    #expect(CGRect(origin: .zero, size: pane).contains(frame), "\(finger) in \(pane)")
                    #expect(ReadoutPlace.distance(from: frame, to: finger) > 29.9, "\(finger) in \(pane)")
                    #expect(!frame.contains(one.point), "\(finger) in \(pane)")
                }
            }
        }
    }

    /// As at the largest text, in a pane where no place is far from a finger
    /// in its middle.
    @Test func oneTooBigToBeClearIsStillInTheViewAndNotOnTheFinger() {
        let pane = CGSize(width: 340, height: 190)
        for one in Self.placed(CGSize(width: 300, height: 86), in: pane) {
            #expect(CGRect(origin: .zero, size: pane).contains(one.frame), "\(one.finger)")
            #expect(!one.frame.contains(one.finger), "\(one.finger)")
        }
    }

    @Test func itIsAboveTheFingerWhereThereIsRoomAndBesideItAtTheTop() {
        let (size, pane) = (CGSize(width: 100, height: 50), CGSize(width: 400, height: 300))
        let above = ReadoutPlace.frame(of: size, finger: CGPoint(x: 200, y: 200), point: nil, in: pane)
        #expect(above == CGRect(x: 150, y: 120, width: 100, height: 50))
        let beside = ReadoutPlace.frame(of: size, finger: CGPoint(x: 200, y: 20), point: nil, in: pane)
        #expect(beside == CGRect(x: 230, y: 6, width: 100, height: 50))
        let edge = ReadoutPlace.frame(of: size, finger: CGPoint(x: 395, y: 20), point: nil, in: pane)
        #expect(edge == CGRect(x: 265, y: 6, width: 100, height: 50))
    }
}
