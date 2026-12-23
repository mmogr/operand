import ExpressionCore
import SwiftUI

/// The suggestions for the slot the cursor is in, as chips in the
/// keypad's context row. A tap on a chip sends its suggestion to `choose`.
struct SuggestionChips: View {
    let suggestions: [SlotSuggestion]
    let choose: (SlotSuggestion) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(suggestions, id: \.self) { suggestion in
                Chip(text: suggestion.text) { choose(suggestion) }
                    .accessibilityLabel(Text(suggestion.name))
                    .accessibilityIdentifier("suggestion \(suggestion.text)")
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
