import Keypad
import SwiftUI

/// One entry of Help over the worksheet, which a long press on its badge opens.
struct HelpEntrySheet: View {
    let entry: HelpEntry

    var body: some View {
        ScrollView { HelpEntryView(entry: entry, pointSize: 24).padding() }
            .padding(.top)
            .foregroundStyle(.white)
            .presentationDetents([.medium, .large])
            .presentationBackground(KeypadView.graphite)
    }
}
