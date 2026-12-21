import Operations
import SwiftUI

/// The operations offered on a selection, as badges in the keypad's
/// context row, in the order the operation table offers them. A tap on a
/// badge sends its offer to `run`.
struct BadgeChips: View {
    let offers: [Offer]
    let run: (Offer) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(offers, id: \.self) { offer in
                Chip(text: offer.badge, isAccent: true) { run(offer) }
                    .accessibilityIdentifier("badge \(offer.badge)")
            }
        }
    }
}
