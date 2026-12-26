import Editor
import SwiftUI
import Worksheet

/// A line's expression, which scrolls sideways where it is wider than its row,
/// the edited one's with its selection and, while it `showsCaret`, its caret,
/// kept in view as it is typed; or as it `was` while a slider moves it. A touch
/// that edits it is sent to `touched` first.
struct LineExpression: View {
    let session: Session
    let line: Worksheet::Line
    let was: Worksheet::Line?
    let showsCaret: Bool
    let pointSize: Double
    let touched: () -> Void
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0

    var body: some View {
        let isEdited = was == nil && line.id == session.editing
        let cursor = isEdited && session.replacing == nil && showsCaret ? session.editor.cursor : nil
        let outset = ExpressionView.outset(fontSize: pointSize * textScale)
        let reach = TouchReach.row(pointSize: pointSize)
        SidewaysScroll(outset: outset) { isWide in
            ExpressionView(
                isEdited ? session.lineEditor.tree : (was ?? line).expression, cursor: cursor,
                selection: isEdited ? session.lineEditor.selection : nil, mark: line.state.unreadablePart,
                rounded: line.rounded, pointSize: pointSize, lifted: session.lifted(line.id), scrollsSideways: isWide,
                reach: CGSize(width: outset, height: reach),
                onDoubleTap: {
                    touched()
                    session.doubleTap(line.id, at: $0)
                },
                onDrag: {
                    touched()
                    session.drag(line.id, from: $0, to: $1)
                },
                onTap: {
                    touched()
                    session.tap(line.id, at: $0)
                }
            )
            .accessibilityAction(named: Text("Delete line")) { session.delete(line.id) }
            .modifier(SpokenCaret(session: session, isHere: cursor != nil))
            // What scrolls takes no touch outside itself, so with its outset it is
            // taller by the reach, and takes no more room. It is over no other row.
            .padding(.vertical, max(0, reach - outset))
        }
        .padding(.vertical, -max(0, reach - outset))
        .anchorPreference(key: MathsPlace.self, value: .bounds) { $0 }
    }
}
