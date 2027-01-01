import Editor
import ExpressionCore
import Keypad
import SwiftUI
import Worksheet

/// Where an answer holds, beneath it: "Only where" and its statements in amber
/// maths with "and" between them, on as many rows as they need and no statement on
/// two; or that it holds only for some values of the names. Of one case of several it
/// is all in quiet words, after "where".
struct ConditionView: View {
    let condition: ConditionForm
    var isOfACase = false

    var body: some View {
        switch condition {
        case .names(let names): SaidOfALine(ConditionForm.sentence(of: names))
        case .statements(let statements):
            if isOfACase {
                StatementsView(lead: Said.whereOneHolds, statements: statements, colour: Quiet.words)
            } else {
                StatementsView(lead: Said.onlyWhere, statements: statements, colour: KeypadView.amber)
            }
        }
    }
}

/// `lead` and then statements in maths, as `ConditionView` says.
struct StatementsView<Colour: ShapeStyle>: View {
    let lead: String
    let statements: [ConditionForm.Statement]
    /// The maths's own.
    let colour: Colour
    /// The size of its words, which are those of a remark, in points.
    @ScaledMetric(relativeTo: .footnote) private var words = 13.0
    /// How far `ExpressionView` scales the size it is given, which is less than
    /// the words grow, as small text grows the most.
    @TextScale private var textScale

    /// The maths is a little larger than the words, as its letters are smaller.
    private var maths: Double { words * 1.3 }

    var body: some View {
        WrappedRow(gap: words / 3, spacing: words / 4) {
            SaidOfALine(lead)
            ForEach(statements.indices, id: \.self) { index in
                if index > 0 { SaidOfALine(Said.and) }
                // One wider than the row is alone on its own and scrolls along it.
                ViewThatFits(in: .horizontal) {
                    drawn(statements[index])
                    SidewaysScroll { _ in drawn(statements[index]) }
                }
                .foregroundStyle(colour)
            }
        }
    }

    private func drawn(_ statement: ConditionForm.Statement) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            side(statement.sides[0])
            ForEach(statement.relations.indices, id: \.self) { index in
                // TeX's thick space, as a relation has in a line.
                sign(statement.relations[index].sign).padding(.horizontal, maths * 5 / 18)
                side(statement.sides[index + 1])
            }
        }
        .fixedSize()
        // The tap is the whole answer's.
        .allowsHitTesting(false)
    }

    private func side(_ side: ConditionForm.Side) -> some View {
        ForEach(side.drawn.indices, id: \.self) { index in
            if index > 0 { sign("/").padding(.horizontal, maths / 12) }
            drawn(side.drawn[index])
        }
    }

    private func drawn(_ tree: ExpressionTree) -> some View {
        ExpressionView(tree, pointSize: maths / textScale)
    }

    private func sign(_ sign: String) -> Text {
        MathFont.stixTwo?.upright(sign, size: maths) ?? Text(sign)
    }
}

/// Its views in a row that ends at the right, on one baseline, and what does not
/// fit in it on rows beneath. A view wider than the width there is has a row of
/// its own, as wide as that.
struct WrappedRow: Layout {
    /// Between two views in a row, and between two rows.
    let gap: Double
    let spacing: Double

    private struct Row {
        var views: [(index: Int, size: ViewDimensions)] = []
        var width = 0.0
        var ascent = 0.0
        var descent = 0.0
    }

    private func rows(within width: Double, _ subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        for index in subviews.indices {
            let ideal = subviews[index].dimensions(in: .unspecified)
            let size =
                ideal.width <= width
                ? ideal : subviews[index].dimensions(in: ProposedViewSize(width: width, height: nil))
            if rows.last.map({ $0.width + gap + size.width > width }) ?? true { rows.append(Row()) }
            var row = rows.removeLast()
            row.width += (row.views.isEmpty ? 0 : gap) + size.width
            row.ascent = max(row.ascent, size[VerticalAlignment.firstTextBaseline])
            row.descent = max(row.descent, size.height - size[VerticalAlignment.firstTextBaseline])
            row.views.append((index, size))
            rows.append(row)
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(within: proposal.width ?? .infinity, subviews)
        return CGSize(
            width: rows.map(\.width).max() ?? 0,
            height: rows.map { $0.ascent + $0.descent }.reduce(0, +) + spacing * Double(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        // Half a point more, as the width measured may be rounded on its way here.
        for row in rows(within: bounds.width + 0.5, subviews) {
            var left = bounds.maxX - row.width
            for (index, size) in row.views {
                subviews[index].place(
                    at: CGPoint(x: left, y: top + row.ascent - size[VerticalAlignment.firstTextBaseline]),
                    proposal: ProposedViewSize(width: size.width, height: size.height))
                left += size.width + gap
            }
            top += row.ascent + row.descent + spacing
        }
    }
}
