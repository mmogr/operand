import SwiftUI

extension ReadoutPlace {
    /// What the words said of a point are to be clear of, in a view of the size
    /// `pane`.
    struct Spot {
        let finger: CGPoint?
        let point: CGPoint?
        let pane: CGSize
        /// The places of the other points.
        var others: [CGPoint] = []
    }

    /// A frame, and how good it is: how clear it is of the finger, then of the point,
    /// as far as it need be, to a hundredth, and then how many others it hides.
    private struct Tried {
        let frame: CGRect
        let merits: [CGFloat]
    }
}

extension ReadoutPlace.Spot {
    /// The frame of what is `size` big: above the finger or the point if there is
    /// room, as a hand is below it, else beside it, below it or in a corner. It is
    /// clear of the finger, then of the point, then of as many of the others as can
    /// be, or as near to that as the view has room for.
    func frame(of size: CGSize) -> CGRect { tried(size).frame }

    /// The frame of what takes `size` of the room it is given. Where it would be on
    /// the point or on another with all the room there is, it is given too little for
    /// the height it took. Where it would be on the point even so it is given only what
    /// is above that, below it or at one side, and is where it is clearest: words may
    /// have to be scrolled to there, which the others are not worth. So it is never on
    /// the point: beside that is always half of the view, less the dot.
    func frame(of size: (CGSize) -> CGSize) -> CGRect {
        let whole = ReadoutPlace.room(in: pane, for: size)
        var best = tried(size(whole))
        let margin = ReadoutPlace.margin
        let rooms = [
            CGSize(width: whole.width, height: best.frame.height - 1),
            CGSize(width: whole.width, height: taken.minY - margin),
            CGSize(width: pane.width - margin - taken.maxX, height: whole.height),
            CGSize(width: taken.minX - margin, height: whole.height),
            CGSize(width: whole.width, height: pane.height - margin - taken.maxY),
        ]
        for (index, room) in rooms.enumerated() where room.width > 0 && room.height > 0 {
            if best.merits.starts(with: index == 0 ? clear : Array(clear.prefix(2))) { break }
            let next = tried(size(room))
            if index == 0 {
                // What takes all of a little less has to be scrolled, and is no lower one.
                // One that is lower and hides as many hides less of the curves.
                if next.frame.height < room.height, !next.merits.lexicographicallyPrecedes(best.merits) { best = next }
            } else if best.merits.lexicographicallyPrecedes(next.merits) {
                best = next
            }
        }
        return best.frame
    }

    /// The middle of what it is beside.
    private var middle: CGPoint { finger ?? point ?? .zero }
    /// How far from there it is to be.
    private var reach: CGFloat { finger == nil ? ReadoutPlace.dot : ReadoutPlace.finger }
    private var fingertip: CGRect { ReadoutPlace.square(middle, reach) }
    private var mark: CGRect? { point.map { ReadoutPlace.square($0, ReadoutPlace.point) } }
    /// All that is under the finger, and the point.
    private var taken: CGRect { mark.map(fingertip.union) ?? fingertip }
    /// The merits of a frame that hides nothing.
    private var clear: [CGFloat] { [reach * 100, ReadoutPlace.point * 100, 0] }

    private func tried(_ size: CGSize) -> ReadoutPlace.Tried {
        let (margin, level) = (ReadoutPlace.margin, middle.y - size.height / 2)
        let across = middle.x - size.width / 2
        let origins = [
            CGPoint(x: across, y: fingertip.minY - size.height),
            CGPoint(x: across, y: (mark ?? fingertip).minY - size.height),
            CGPoint(x: fingertip.maxX, y: level), CGPoint(x: fingertip.minX - size.width, y: level),
            CGPoint(x: taken.maxX, y: level), CGPoint(x: taken.minX - size.width, y: level),
            CGPoint(x: across, y: fingertip.maxY),
            .zero, CGPoint(x: pane.width, y: 0), CGPoint(x: 0, y: pane.height), CGPoint(x: pane.width, y: pane.height),
            // As near, but further to one side.
            CGPoint(x: fingertip.minX, y: fingertip.minY - size.height),
            CGPoint(x: fingertip.maxX - size.width, y: fingertip.minY - size.height),
            CGPoint(x: fingertip.maxX, y: 0), CGPoint(x: fingertip.minX - size.width, y: 0),
            CGPoint(x: fingertip.maxX, y: pane.height), CGPoint(x: fingertip.minX - size.width, y: pane.height),
        ]
        let tried = origins.map { origin in
            let frame = CGRect(
                origin: CGPoint(
                    x: max(min(origin.x, pane.width - margin - size.width), margin),
                    y: max(min(origin.y, pane.height - margin - size.height), margin)), size: size)
            return ReadoutPlace.Tried(frame: frame, merits: merits(of: frame))
        }
        return tried.dropFirst().reduce(tried[0]) { $0.merits.lexicographicallyPrecedes($1.merits) ? $1 : $0 }
    }

    private func merits(of frame: CGRect) -> [CGFloat] {
        let onPoint = ReadoutPlace.point
        func distance(to place: CGPoint) -> CGFloat { ReadoutPlace.distance(from: frame, to: place) }
        return [
            (min(distance(to: middle), reach) * 100).rounded(),
            (min(point.map(distance) ?? onPoint, onPoint) * 100).rounded(),
            -CGFloat(others.count { distance(to: $0) < onPoint }),
        ]
    }
}
