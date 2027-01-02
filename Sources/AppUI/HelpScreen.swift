import SwiftUI

/// Help: how a function is defined and called, how equations are solved together, what a
/// held key offers, then
/// every operation of the table, in its order, and Plot, as its worked
/// examples. It holds no words of its own about an operation.
struct HelpScreen: View {
    static let title = "Help"
    @Environment(\.dismiss) private var close

    var body: some View {
        List(HelpEntry.all) { entry in
            HelpEntryView(entry: entry, pointSize: 22)
        }
        .navigationTitle(Self.title)
        .closes(close)
    }
}
