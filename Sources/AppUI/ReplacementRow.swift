import Editor
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// The row above the keypad that asks what goes in place of a name: the badge's
/// name, then `x =` and the slot the keypad fills, drawn with its caret and any
/// selection as a line is, the button for its tools, and Cancel, a cross in the
/// largest text sizes. What cannot go there says why beneath, with the part
/// that does not read marked.
struct ReplacementRow: View {
    let session: Session
    let replacement: Replacement
    let pointSize: Double
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let refusal = session.replacementRefusal
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: replacement.offer.badge, replacement: nil)
            HStack {
                slot(marking: refusal)
                LineToolsButton(
                    isOffered: session.editor.offersTools,
                    width: LineToolsButton.width(pointSize: pointSize * textScale),
                    action: session.openTools)
                Button {
                    session.cancelReplacement()
                } label: {
                    if textSize.isAccessibilitySize { Image(systemName: "xmark") } else { Text("Cancel") }
                }
                .accessibilityLabel(Text("Cancel"))
                .buttonStyle(.bordered)
                .tint(KeypadView.amber)
            }
            if let refusal {
                // It scrolls where it is taller than what is left above the keypad.
                ViewThatFits(in: .vertical) {
                    Text(refusal.sentence).fixedSize(horizontal: false, vertical: true)
                    ScrollView { Text(refusal.sentence).frame(maxWidth: .infinity, alignment: .leading) }
                }
                .font(.callout).foregroundStyle(Quiet.words)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.06))
        .accessibilityElement(children: .contain)
    }

    /// `x =` and what is typed, which scrolls to its end as it grows there.
    private func slot(marking refusal: LineError?) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .firstTextBaseline, spacing: pointSize / 4) {
                    ExpressionView(replacement.head, pointSize: pointSize).allowsHitTesting(false)
                    ExpressionView(
                        session.editor.tree, cursor: session.editor.cursor, selection: session.editor.selection,
                        mark: refusal.flatMap { LineState.refused($0).unreadablePart }, pointSize: pointSize,
                        onDoubleTap: { session.doubleTapReplacement(at: $0) },
                        onDrag: { session.dragReplacement(from: $0, to: $1) },
                        onTap: { session.tapReplacement(at: $0) }
                    )
                    .modifier(SpokenCaret(session: session, isHere: true))
                    .id(Self.typed)
                }
                .padding(2)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onChange(of: session.editor.tree) { _, tree in
                guard session.editor.cursor == Cursor(slot: .root, offset: tree.root.nodes.count) else { return }
                proxy.scrollTo(Self.typed, anchor: .trailing)
            }
        }
    }

    /// The identity of what is typed, for the scroll.
    private static let typed = "typed"
}
