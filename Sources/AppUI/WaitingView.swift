import Keypad
import SwiftUI
import Worksheet

/// What a waiting line shows in place of its answer (`LineProgress`): a
/// working mark, or the sentence that the engine is loading, then Cancel,
/// which sends `cancel`.
struct WaitingView: View {
    let progress: LineProgress
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if let sentence = progress.sentence {
                Text(sentence).font(.callout).foregroundStyle(.secondary)
            } else {
                ProgressView().accessibilityLabel(Text("Working"))
            }
            Button("Cancel", action: cancel)
                .buttonStyle(.bordered)
                .tint(KeypadView.amber)
        }
    }
}
