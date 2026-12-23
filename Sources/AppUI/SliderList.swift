import SwiftUI
import Worksheet

/// The sliders beneath the graph, one row for each name its curves use whose
/// definition is a plain number, in the order of the lines that define them.
/// They scroll when they have less room than they need.
struct SliderList: View {
    let session: Session
    let sliders: [Worksheet::Slider]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(sliders) { SliderRow(session: session, slider: $0) }
            }
            .padding(.horizontal)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.white.opacity(0.06))
    }
}
