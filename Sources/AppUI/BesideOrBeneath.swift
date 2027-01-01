import SwiftUI

/// Two views on one row that ends at the right, or, where they do not fit on it, the
/// second beneath the first. A view between them, if there is one, is a rule as tall as
/// `rule` that is there only while they are on one row.
///
/// It is measured with all the room it asks for and then given just that, which may be
/// less by what is lost in adding widths up, so half a point too wide fits.
struct BesideOrBeneath: Layout {
    /// The least space between the two on one row, and beneath each other.
    let gap: Double
    let spacing: Double
    var rule = 0.0
    /// How the two stand on one row.
    var isOnOneBaseline = false

    private struct Placed {
        let isBeside: Bool
        let sizes: [ViewDimensions]
        let size: CGSize
        /// How far down the row's own line, on which each stands, is.
        let line: Double
    }

    private func line(of size: ViewDimensions) -> Double {
        isOnOneBaseline ? size[VerticalAlignment.firstTextBaseline] : size.height / 2
    }

    private func placed(in width: Double, _ subviews: Subviews) -> Placed {
        let ends = [subviews[0], subviews[subviews.count - 1]]
        let ideals = ends.map { $0.dimensions(in: .unspecified) }
        let row = ideals[0].width + gap + ideals[1].width
        guard row > width + 0.5 else {
            let above = ideals.map(line).max() ?? 0
            let below = ideals.map { $0.height - line(of: $0) }.max() ?? 0
            return Placed(
                isBeside: true, sizes: ideals, size: CGSize(width: row, height: max(above + below, rule)),
                line: max(above, rule / 2))
        }
        let sizes = zip(ends, ideals).map { view, ideal in
            ideal.width <= width + 0.5 ? ideal : view.dimensions(in: ProposedViewSize(width: width, height: nil))
        }
        return Placed(
            isBeside: false, sizes: sizes,
            size: CGSize(
                width: max(sizes[0].width, sizes[1].width), height: sizes[0].height + spacing + sizes[1].height),
            line: 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        placed(in: proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let placed = placed(in: bounds.width, subviews)
        let (first, last) = (placed.sizes[0], placed.sizes[1])
        func place(_ index: Int, _ size: ViewDimensions, left: Double, top: Double) {
            // A word is not put on a row of its own for what was lost in the measure.
            subviews[index].place(
                at: CGPoint(x: left, y: top), proposal: ProposedViewSize(width: size.width + 0.5, height: size.height))
        }
        let left = bounds.maxX - last.width
        if placed.isBeside {
            place(0, first, left: left - gap - first.width, top: bounds.minY + placed.line - line(of: first))
            place(subviews.count - 1, last, left: left, top: bounds.minY + placed.line - line(of: last))
        } else {
            place(0, first, left: bounds.maxX - first.width, top: bounds.minY)
            place(subviews.count - 1, last, left: left, top: bounds.maxY - last.height)
        }
        guard subviews.count > 2 else { return }
        subviews[1].place(
            at: CGPoint(x: left - gap / 2, y: bounds.minY + placed.line), anchor: .center,
            proposal: placed.isBeside ? ProposedViewSize(width: 1, height: rule) : .zero)
    }
}
