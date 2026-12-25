import Keypad
import SwiftUI

/// The sentence that the engine is loading, where that takes long and a line
/// waits for it: over the top of the lines, so no line moves as it comes or goes.
/// It takes no touch, and its text grows no further than leaves the lines in view.
struct LoadingNotice: View {
    let session: Session

    var body: some View {
        if let sentence = session.loadingSentence {
            Text(sentence)
                .font(.callout)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(KeypadView.graphite))
                .overlay { Capsule().strokeBorder(.white.opacity(0.25)) }
                .padding(.top, 6)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .allowsHitTesting(false)
        }
    }
}
