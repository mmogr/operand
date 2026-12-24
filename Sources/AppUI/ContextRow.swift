import SwiftUI

/// The keypad's context row: Plot when the whole line can be plotted, the
/// badges, or why there are none, and the path of the selection, with Delete
/// beside them, where they do not scroll it away, when the whole of the line is
/// selected; or with nothing selected Select, the matrix edits for the cursor's
/// place and the suggestions for its slot, which the editor gives only then. A
/// tap on Plot sends `plot`, and a long press on it or on a badge sends its
/// entry of Help to `showExample`.
struct ContextRow: View {
    let session: Session
    let plot: () -> Void
    let showExample: (HelpEntry) -> Void

    var body: some View {
        if session.editor.selection == nil {
            HStack(spacing: 6) {
                if session.editor.offersSelect {
                    Chip(text: "Select") { session.selectBesideCaret() }
                        .accessibilityHint(Text("Selects the part of the line beside the caret."))
                }
                MatrixChips(edits: session.editor.matrixEdits) { session.apply($0) }
                SuggestionChips(suggestions: session.editor.suggestions) { session.choose($0) }
            }
        } else {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) { selected }
                if session.offersDelete { DeleteChip { session.delete(session.editing) } }
            }
        }
    }

    /// What is offered on the selection, and its path.
    private var selected: some View {
        HStack(spacing: 6) {
            if session.offersPlot {
                Chip(text: HelpEntry.plot.name, isAccent: true, hold: { showExample(.plot) }, action: plot)
                    .accessibilityIdentifier("badge \(HelpEntry.plot.name)")
            }
            BadgeChips(
                offers: session.offers,
                showExample: { offer in
                    HelpEntry.all.first { $0.id == offer.operation.rawValue }.map(showExample)
                }, run: { session.run($0) })
            if let sentence = session.noOffers {
                Text(sentence).font(.callout).foregroundStyle(.secondary)
                    .accessibilityIdentifier("no operation")
            }
            PathChips(levels: session.editor.path, selected: session.editor.selection) { session.select($0) }
        }
    }
}
