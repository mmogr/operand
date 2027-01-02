import SwiftUI

/// The row above the keypad that asks for what an operation takes beside the line, while it is
/// asked for: what goes in place of a name, with the tools for what is typed there, or which
/// letters a system is solved for. There is none otherwise.
struct AskedRow: View {
    let session: Session
    let pointSize: Double
    /// The tools for what the keypad edits.
    let tools: () -> [LineTool]
    /// A touch in the slot that is filled.
    let touched: () -> Void

    var body: some View {
        if let asked = session.replacing {
            ReplacementRow(session: session, replacement: asked.replacement, pointSize: pointSize)
                .simultaneousGesture(TapGesture().onEnded(touched))
                .modifier(BesideLine(tools: tools()))
                // The lines give way to what it says of what is typed there.
                .layoutPriority(1)
        } else if let choice = session.choosing {
            LettersRow(session: session, choice: choice, pointSize: pointSize).layoutPriority(1)
        }
    }
}
