import SwiftUI

/// An element for VoiceOver on each curve drawn, over the graph and seen by
/// no one. Swiping up or down on it traces the curve a step at a time, and its
/// value is what is said of the point. It takes no touch. It is on the point,
/// or as near as keeps all of it in the graph, whose own frame VoiceOver would
/// draw past its edges otherwise.
struct TracedCurves: View {
    let model: GraphModel
    /// The least width and height of a thing to be touched.
    static let side: CGFloat = 44

    var body: some View {
        ForEach(model.curves.filter { model.drawn[$0.id] != nil }) { curve in
            let trace = model.trace.flatMap { $0.curve.id == curve.id ? $0 : nil }
            Color.clear
                .frame(width: Self.side, height: Self.side)
                .accessibilityElement()
                .accessibilityLabel(Text("Trace curve, \(curve.style.spoken)"))
                .accessibilityValue(Text(trace.map { TraceWords($0).spoken } ?? ""))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: model.trace(curve, by: 1)
                    case .decrement: model.trace(curve, by: -1)
                    @unknown default: break
                    }
                }
                .position(
                    Self.middle(near: (trace ?? model.stepped(curve, by: 0))?.finger ?? .zero, in: model.size ?? .zero)
                )
                // VoiceOver reads the value as it is just after the swipe,
                // which may be before the height comes, or the words that say
                // why it has not.
                .onChange(of: trace.flatMap { TraceWords($0).value }) { _, value in
                    guard let trace, !trace.isHeld, value != nil else { return }
                    AccessibilityNotification.Announcement(TraceWords(trace).spoken).post()
                }
        }
        .allowsHitTesting(false)
    }

    /// Where the middle of an element goes, in a graph of the size `pane`.
    static func middle(near point: CGPoint, in pane: CGSize) -> CGPoint {
        CGPoint(
            x: max(side / 2, min(point.x, pane.width - side / 2)),
            y: max(side / 2, min(point.y, pane.height - side / 2)))
    }
}
