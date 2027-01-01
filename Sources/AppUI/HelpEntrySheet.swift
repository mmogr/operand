import Keypad
import SwiftUI

/// One entry of Help over the worksheet, which a long press on its badge opens. It is
/// as tall as the entry, or as the screen for one that is taller, which then scrolls.
struct HelpEntrySheet: View {
    let entry: HelpEntry
    /// How tall the entry is, once it is laid out.
    @State private var height: Double?
    private static let margin = 16.0

    var body: some View {
        ScrollView {
            HelpEntryView(entry: entry, pointSize: 24).padding(Self.margin)
                .onGeometryChange(for: Double.self) {
                    $0.size.height
                } action: {
                    height = $0
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .padding(.top, Self.margin)
        .foregroundStyle(.white)
        .presentationDetents([height.map { .height($0 + Self.margin) } ?? .medium])
        .presentationBackground(KeypadView.graphite)
    }
}
