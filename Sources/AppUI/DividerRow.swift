import Keypad
import SwiftUI

/// A section's divider: a rule with the section's title, edited in place,
/// and, when the section is folded, how many lines it holds, beneath the title in
/// the largest text sizes. A tap on the
/// divider, away from its title, sends `toggle`, which folds the section or
/// unfolds it; each edit to the title is sent to `retitle`, and `typing` is told
/// as the title begins to be typed and as it no longer is.
struct DividerRow: View {
    let title: String
    let isFolded: Bool
    let lineCount: Int
    let retitle: (String) -> Void
    let toggle: () -> Void
    let typing: (Bool) -> Void
    @FocusState private var isTyped: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isFolded ? "chevron.right" : "chevron.down")
                .foregroundStyle(KeypadView.amber)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                TitleRoom {
                    field
                    // The field cuts its own placeholder off where that takes two rows,
                    // so it is clear, and is there for VoiceOver.
                    Text(title.isEmpty ? Self.untitled : title).font(.headline).foregroundStyle(Quiet.words)
                        .padding(.vertical, 0.8)  // About what a field has over its letters and beneath.
                        .opacity(title.isEmpty ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
                    Text(Self.untitled).font(.headline).hidden()
                }
                if isFolded, textSize.isAccessibilitySize { folded }
            }
            .layoutPriority(1)
            Rectangle().fill(Quiet.divider).frame(height: 1)
            if isFolded, !textSize.isAccessibilitySize { folded.fixedSize() }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text(isFolded ? "Unfold section" : "Fold section")) { toggle() }
    }

    /// What is in the place of a title there is none of.
    private static let untitled = "Untitled section"

    /// The title, on as many rows as it takes. A field of more than one row is given a
    /// new line by the return key, which ends the title here.
    private var field: some View {
        TextField(
            "Section title", text: Binding(get: { title }, set: type),
            prompt: Text(Self.untitled).foregroundStyle(.clear), axis: .vertical
        )
        .font(.headline)
        .textFieldStyle(.plain)
        .focused($isTyped)
        .onChange(of: isTyped) { typing(isTyped) }
        // A row that goes is not told that its field lost the focus, nor one
        // that comes straight back that its field has it still, as when the
        // list gets shorter.
        .onAppear { if isTyped { typing(true) } }
        .onDisappear { typing(false) }
        .accessibilityLabel(Text("Section title"))
        .accessibilityAddTraits(.isHeader)
    }

    private func type(_ text: String) {
        if let title = Self.title(typed: text, over: title) { return retitle(title) }
        // Once the field is done with the new line, as with a field of one row: before
        // that the list is laid out for the keypad that comes back with its lines moved.
        Task { SystemKeyboard.putAway() }
    }

    /// The title once `text` is in the field in place of `title`: its rows, as of what
    /// was pasted, as one, or `nil` where all that came is the return key's new line.
    nonisolated static func title(typed text: String, over title: String) -> String? {
        let rows = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        if rows.count > 1, rows.joined() == title { return nil }
        return rows.joined(separator: " ")
    }

    private var folded: some View {
        Text(Self.folded(lineCount)).font(.caption).foregroundStyle(Quiet.words)
    }

    /// What a folded divider says of the lines it hides.
    nonisolated static func folded(_ count: Int) -> String {
        count == 1 ? "1 line folded" : "\(count) lines folded"
    }
}

/// A field as wide as its title, up to the width there is, and no narrower than its
/// placeholder, so that a tap beside a short title is not on it, and as tall as the
/// rows the title takes. It is given the field, then its title, or the placeholder
/// where there is none, and the placeholder, both as text.
///
/// The widths and the height are those of the text. The field takes all the width it
/// is given, and is a row taller for a moment as it is given the return key's new
/// line, which moved every line of a list at its end.
struct TitleRoom: Layout {
    /// What a field whose title fits has beside its letters, over what is after it:
    /// no more than the two spaces around the rule, or the margin of the row. One just
    /// as wide as its title has been seen to put the last word on another row.
    static let beside = 16.0

    /// How wide the field is in the row, and how wide it is drawn, of a title
    /// `title` points wide where there are `room`.
    nonisolated static func widths(title: Double, placeholder: Double, room: Double) -> (taken: Double, drawn: Double) {
        let taken = min(max(title, placeholder), room)
        return (taken, title <= room ? max(taken, title + beside) : taken)
    }

    private func widths(in room: CGFloat?, _ subviews: Subviews) -> (taken: Double, drawn: Double) {
        let (title, placeholder) = (subviews[1].sizeThatFits(.unspecified), subviews[2].sizeThatFits(.unspecified))
        return Self.widths(title: title.width, placeholder: placeholder.width, room: room.map(Double.init) ?? .infinity)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(in: proposal.width, subviews)
        let room = ProposedViewSize(width: widths.drawn, height: nil)
        return CGSize(width: widths.taken, height: subviews[1].sizeThatFits(room).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = widths(in: proposal.width, subviews)
        let room = ProposedViewSize(width: widths.drawn, height: bounds.height)
        for subview in subviews { subview.place(at: bounds.origin, proposal: room) }
    }
}
