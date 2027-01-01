import SwiftUI

/// A line's expression and what is at its right, its answer or what stands
/// in place of one: side by side where both fit, and otherwise the second on
/// a row beneath, at the right if it is narrower than the row. Each is given
/// no more than the row's width. The views are the same ones either way, so
/// a touch goes on while an answer comes that moves it.
///
/// A view marked `isOverLine` takes no room: it starts where the line does,
/// and may go on over what is at its right. So a number a slider moves has
/// no say in how tall the row is.
///
/// A view marked `isBeneathLine` is on a row beneath whether or not it fits, so that
/// the line stays where it is as that one grows and shrinks.
///
/// The edited line has a button after both, in the `end` points at the right.
/// Whether the two fit side by side goes by what those leave of the row in every
/// line, so none gets another height as it begins to be edited or no longer is.
/// Only then does the answer make room for the button.
struct LineAndAnswer: Layout {
    /// The least space between the two side by side, and between the rows.
    let gap: Double
    let spacing: Double

    /// The least width a sentence at the right is read in, as `sentence` scaled by
    /// the reader's text size, or `nil` for what does not wrap. A sentence is
    /// beside the line if that leaves it so much, and half the row.
    let wraps: Double?

    /// No more than half of a narrow row, in points at the usual text size.
    static let sentence = 130.0

    /// The room for the button at the end of the edited line.
    let end: Double
    let isEdited: Bool

    /// Whether an expression `line` points wide and what is at its right,
    /// `answer` wide, are side by side in a row `width` wide.
    static func isBeside(line: Double, answer: Double, gap: Double, width: Double, wraps: Double?) -> Bool {
        line + gap + (wraps.map { min(answer, max($0, width / 2)) } ?? answer) <= width
    }

    /// Marks what goes over the line.
    struct OverLine: LayoutValueKey {
        static let defaultValue = false
    }

    /// Marks what is always beneath the line.
    struct BeneathLine: LayoutValueKey {
        static let defaultValue = false
    }

    private struct Placed {
        let isBeside: Bool
        let line: CGSize
        let answer: CGSize
    }

    private func placed(width: Double, _ subviews: [LayoutSubview]) -> Placed {
        let ideals = subviews.map { $0.sizeThatFits(.unspecified) }
        func size(_ index: Int, within room: Double) -> CGSize {
            guard index < subviews.count else { return .zero }
            return ideals[index].width <= room
                ? ideals[index] : subviews[index].sizeThatFits(ProposedViewSize(width: room, height: nil))
        }
        let line = size(0, within: isEdited ? width - end : width)
        let answer = ideals.count > 1 ? ideals[1].width : 0
        let width = width - end
        let isBeside =
            answer == 0
            || !subviews[1][BeneathLine.self]
                && Self.isBeside(line: ideals[0].width, answer: answer, gap: gap, width: width, wraps: wraps)
        return Placed(
            isBeside: isBeside, line: line, answer: size(1, within: isBeside ? max(0, width - line.width - gap) : width)
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let subviews = subviews.filter { !$0[OverLine.self] }
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(gap, +)
        let width = proposal.width.map { $0.isFinite ? $0 : ideal } ?? ideal
        let placed = placed(width: width, subviews)
        let height =
            placed.isBeside
            ? max(placed.line.height, placed.answer.height) : placed.line.height + spacing + placed.answer.height
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let over = subviews.filter { $0[OverLine.self] }
        let subviews = subviews.filter { !$0[OverLine.self] }
        guard let line = subviews.first else { return }
        let placed = placed(width: bounds.width, subviews)
        let above = placed.isBeside ? bounds.midY - placed.line.height / 2 : bounds.minY
        line.place(at: CGPoint(x: bounds.minX, y: above), proposal: ProposedViewSize(placed.line))
        for view in over {
            let middle = CGPoint(x: bounds.minX, y: above + placed.line.height / 2)
            view.place(at: middle, anchor: .leading, proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
        guard let answer = subviews.dropFirst().first else { return }
        let top = placed.isBeside ? bounds.midY - placed.answer.height / 2 : bounds.maxY - placed.answer.height
        answer.place(
            at: CGPoint(x: bounds.maxX - (isEdited ? end : 0) - placed.answer.width, y: top),
            proposal: ProposedViewSize(placed.answer))
    }
}

extension View {
    /// Puts this over the line of a `LineAndAnswer`, with no room of its own.
    func isOverLine() -> some View {
        layoutValue(key: LineAndAnswer.OverLine.self, value: true)
    }

    /// Puts this on the row beneath the line of a `LineAndAnswer`, if `isBeneath`.
    func isBeneathLine(_ isBeneath: Bool) -> some View {
        layoutValue(key: LineAndAnswer.BeneathLine.self, value: isBeneath)
    }
}
