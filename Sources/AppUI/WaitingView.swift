import Keypad
import SwiftUI
import Worksheet

/// What a waiting line shows where its answer comes (`LineProgress`): a ring
/// that turns with a small square in it, which a tap stops with `cancel`. It is
/// the same while the engine loads and while the line is worked out, and has the
/// room of a `SameMark`, so its row is as tall as one that has that. The touch it
/// takes reaches past the row, and ends at the right where the mark does, so it is
/// not over the button at the end of the edited line.
struct WaitingView: View {
    let progress: LineProgress
    let cancel: () -> Void
    @ScaledMetric(relativeTo: .callout) private var ring = 20.0

    private static let touch = 44.0

    var body: some View {
        SameMark().hidden().overlay(alignment: .trailing) {
            Button(action: cancel) {
                StopRing(size: min(Self.touch, ring))
                    .frame(width: Self.touch, height: Self.touch, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(progress.sentence))
            .accessibilityHint(Text("Cancels it."))
            .accessibilityInputLabels([Text("Cancel")])
            .accessibilityAction(named: Text("Cancel"), cancel)
        }
    }
}

/// A ring `size` points across, a part of it brighter, which turns unless motion
/// is to be reduced, with a square in it.
private struct StopRing: View {
    let size: Double
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var hasTurned = false

    var body: some View {
        let width = size / 10
        ZStack {
            Circle().stroke(.white.opacity(0.25), lineWidth: width)
            Circle().trim(from: 0, to: 0.3)
                .stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: width, lineCap: .round))
                .animation(isStill ? nil : .linear(duration: 1).repeatForever(autoreverses: false)) {
                    $0.rotationEffect(.degrees(hasTurned && !isStill ? 270 : -90))
                }
            RoundedRectangle(cornerRadius: width / 2).fill(KeypadView.amber)
                .frame(width: size * 0.32, height: size * 0.32)
        }
        .padding(width / 2)
        .frame(width: size, height: size)
        .onAppear { hasTurned = true }
    }
}
