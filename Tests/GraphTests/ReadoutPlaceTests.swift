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

    /// As beside the lowest point of a curve, with a root on each side above.
    @Test func itIsWhereItHidesTheFewestOtherPoints() {
        let (size, pane) = (CGSize(width: 100, height: 50), CGSize(width: 400, height: 300))
        let point = CGPoint(x: 200, y: 150)
        let above = [CGPoint(x: 170, y: 110), CGPoint(x: 230, y: 110)]
        let under = ReadoutPlace.frame(of: size, finger: point, point: point, in: pane, others: above)
        #expect(above.allSatisfy { ReadoutPlace.distance(from: under, to: $0) >= ReadoutPlace.point })
        #expect(ReadoutPlace.distance(from: under, to: point) > 29.9)
        // It never comes nearer the finger for them.
        let around = stride(from: 0.0, through: 400, by: 20).flatMap { across in
            stride(from: 0.0, through: 300, by: 20).map { CGPoint(x: across, y: $0) }
        }
        let crowded = ReadoutPlace.frame(of: size, finger: point, point: point, in: pane, others: around)
        #expect(ReadoutPlace.distance(from: crowded, to: point) > 29.9)
    }

    /// So that a tap beside it can always close it.
    @Test func oneThatWouldFillTheViewLeavesAnEdgeOfItClear() {
        let pane = CGSize(width: 382, height: 384)
        func height(of view: CGSize) -> CGFloat {
            let size: (CGSize) -> CGSize = {
                CGSize(width: min(view.width, $0.width), height: min(view.height, $0.height))
            }
            return size(ReadoutPlace.room(in: pane, for: size)).height
        }
        #expect(height(of: CGSize(width: 900, height: 900)) == 334)
        #expect(height(of: CGSize(width: 300, height: 900)) == 372)
        #expect(height(of: CGSize(width: 900, height: 200)) == 200)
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

    /// No finger is there to be clear of, so it is not sent to a corner for
    /// want of the room one takes.
    @Test func itIsCloseToAPointNoFingerIsOn() {
        let (size, pane) = (CGSize(width: 150, height: 115), CGSize(width: 382, height: 384))
        let point = CGPoint(x: 235, y: 148)
        let tapped = ReadoutPlace.frame(of: size, finger: nil, point: point, in: pane)
        #expect(tapped == CGRect(x: 160, y: 15, width: 150, height: 115))
    }

    /// What is said of a marked point: `tall` if there is the room, or else `low`, of
    /// which it scrolls what does not fit.
    private static func card(tall: CGSize, low: CGSize) -> (CGSize) -> CGSize {
        { room in
            if tall.width <= room.width, tall.height <= room.height { return tall }
            return CGSize(width: min(low.width, room.width), height: min(low.height, room.height))
        }
    }

    /// In the graph of an iPhone SE beneath many lines, that with four sliders, and one
    /// in the largest text, wherever the point is.
    @Test func theCardOfAMarkedPointIsNeverOnIt() {
        let small = Self.card(tall: CGSize(width: 160, height: 112), low: CGSize(width: 130, height: 76))
        let large = Self.card(tall: CGSize(width: 500, height: 300), low: CGSize(width: 330, height: 220))
        let panes = [(361, 234), (361, 146), (382, 540)].map { CGSize(width: $0.0, height: $0.1) }
        for pane in panes {
            for card in [small, large] {
                for across in stride(from: 0, through: pane.width, by: 19) {
                    for down in stride(from: 0, through: pane.height, by: 13) {
                        let point = CGPoint(x: across, y: down)
                        let frame = ReadoutPlace.Spot(finger: nil, point: point, pane: pane).frame(of: card)
                        #expect(ReadoutPlace.distance(from: frame, to: point) > 17.9, "\(point) in \(pane)")
                        #expect(CGRect(origin: .zero, size: pane).contains(frame), "\(point) in \(pane)")
                    }
                }
            }
        }
    }

    /// As at the root 2 of x² − 4 there: the tall one has room above neither, and the
    /// low one is clear of the point, the other root and the lowest point.
    @Test func theCardOfAMarkedPointIsLowerWhereThatHidesNoOther() {
        let card = Self.card(tall: CGSize(width: 160, height: 112), low: CGSize(width: 130, height: 76))
        let pane = CGSize(width: 361, height: 234)
        let (root, others) = (CGPoint(x: 216, y: 117), [CGPoint(x: 144, y: 117), CGPoint(x: 180, y: 189)])
        let frame = ReadoutPlace.Spot(finger: nil, point: root, pane: pane, others: others).frame(of: card)
        #expect(frame.height == 76 && frame.maxY <= root.y - 18)
        // With the room for it the tall one is there.
        let high = CGSize(width: 361, height: 400)
        let tall = ReadoutPlace.Spot(finger: nil, point: CGPoint(x: 216, y: 200), pane: high).frame(of: card)
        #expect(tall.height == 112 && tall.maxY == 182)
    }

    /// In a graph with no place clear of them all it is over another point, with all of
    /// its words in view.
    @Test func theCardOfAMarkedPointDoesNotScrollToSpareAnother() {
        let card = Self.card(tall: CGSize(width: 160, height: 112), low: CGSize(width: 143, height: 77))
        let (root, others) = (CGPoint(x: 220, y: 70), [CGPoint(x: 146, y: 70), CGPoint(x: 183, y: 135)])
        let frame = ReadoutPlace.Spot(
            finger: nil, point: root, pane: CGSize(width: 366, height: 141), others: others
        ).frame(of: card)
        #expect(frame.size == CGSize(width: 143, height: 77) && ReadoutPlace.distance(from: frame, to: root) > 17.9)
    }
}
