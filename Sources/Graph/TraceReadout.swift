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
                ReadoutCard(styles: [trace.curve.style]) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(words.place)
                        // The line is there before its height, so the words
                        // keep their size as they change.
                        Text(words.value ?? "y").opacity(words.value == nil ? 0 : 1)
                    }
                    .font(.callout.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
