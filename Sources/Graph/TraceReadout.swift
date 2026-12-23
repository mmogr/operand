import SwiftUI

/// The point traced and what is said of it, over the graph, in the colour and
/// dash of its curve. The words are never under the finger, nor past the
/// graph's edges. Both are read out by the curve's own element (`GraphView`).
struct TraceReadout: View {
    let trace: Trace
    /// Where the point is, or `nil` where the curve has none.
    let place: CGPoint?

    var body: some View {
        let words = TraceWords(trace)
        ZStack(alignment: .topLeading) {
            if let place {
                Circle().fill(trace.curve.style.color)
                    .stroke(GraphColors.ground, lineWidth: 2)
                    .frame(width: 13, height: 13)
                    .position(place)
            }
            BesideFinger(finger: trace.finger, point: place) {
                HStack(spacing: 8) {
                    CurveMark(trace.curve.style, isDrawn: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(words.place)
                        // The line is there before its height, so the words
                        // keep their size as they change.
                        Text(words.value ?? "y").opacity(words.value == nil ? 0 : 1)
                    }
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(GraphColors.ground.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).stroke(GraphColors.axis) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Puts one view beside a finger, inside the view it is in.
private struct BesideFinger: Layout {
    let finger: CGPoint
    let point: CGPoint?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let room = bounds.insetBy(dx: ReadoutPlace.margin, dy: ReadoutPlace.margin).size
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(room))
            let frame = ReadoutPlace.frame(of: size, finger: finger, point: point, in: bounds.size)
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(size))
        }
    }
}

/// Where what is said of a traced point goes.
enum ReadoutPlace {
    /// How far it is kept from the view's edges.
    static let margin: CGFloat = 6
    /// How far from the middle of a finger is under it.
    static let finger: CGFloat = 30
    /// How far from the point is on it.
    static let point: CGFloat = 12

    /// The frame, in a view of the size `pane`, of what is `size` big: above
    /// the finger or the point if there is room, as a hand is below it, else
    /// beside it, below it or in a corner. It is clear of the finger and then of the point,
    /// or as near to that as the view has room for.
    static func frame(of size: CGSize, finger: CGPoint, point: CGPoint?, in pane: CGSize) -> CGRect {
        let fingertip = square(finger, Self.finger)
        let mark = point.map { square($0, Self.point) }
        let (left, right) = (min(fingertip.minX, mark?.minX ?? .infinity), max(fingertip.maxX, mark?.maxX ?? 0))
        let level = finger.y - size.height / 2
        let far = CGPoint(x: pane.width, y: pane.height)
        let origins = [
            CGPoint(x: finger.x - size.width / 2, y: fingertip.minY - size.height),
            CGPoint(x: finger.x - size.width / 2, y: (mark ?? fingertip).minY - size.height),
            CGPoint(x: fingertip.maxX, y: level), CGPoint(x: fingertip.minX - size.width, y: level),
            CGPoint(x: right, y: level), CGPoint(x: left - size.width, y: level),
            CGPoint(x: finger.x - size.width / 2, y: fingertip.maxY),
            .zero, CGPoint(x: far.x, y: 0), CGPoint(x: 0, y: far.y), far,
        ]
        let frames = origins.map { origin in
            CGRect(
                origin: CGPoint(
                    x: max(min(origin.x, pane.width - margin - size.width), margin),
                    y: max(min(origin.y, pane.height - margin - size.height), margin)), size: size)
        }
        // How clear each is of the finger, then of the point, as far as it
        // need be.
        let gaps = frames.map { frame in
            (
                min(distance(from: frame, to: finger), Self.finger),
                min(point.map { distance(from: frame, to: $0) } ?? Self.point, Self.point)
            )
        }
        let best = gaps.indices.dropFirst().reduce(0) { gaps[$1] > gaps[$0] ? $1 : $0 }
        return frames[best]
    }

    /// How far `point` is outside `frame`, or 0 inside it.
    static func distance(from frame: CGRect, to point: CGPoint) -> CGFloat {
        hypot(
            max(frame.minX - point.x, point.x - frame.maxX, 0), max(frame.minY - point.y, point.y - frame.maxY, 0))
    }

    private static func square(_ middle: CGPoint, _ reach: CGFloat) -> CGRect {
        CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2)
    }
}
