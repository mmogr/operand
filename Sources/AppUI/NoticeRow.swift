import Keypad
import SwiftUI

/// A sentence about the worksheet's file, above its lines, with OK when it
/// can be dismissed, which sends `dismiss`.
struct NoticeRow: View {
    let sentence: String
    let dismiss: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(KeypadView.amber)
                .accessibilityHidden(true)
            Text(sentence).font(.callout)
            Spacer(minLength: 0)
            if let dismiss { Button("OK", action: dismiss).tint(KeypadView.amber) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
