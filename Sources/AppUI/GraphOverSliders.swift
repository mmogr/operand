import SwiftUI

/// The graph with the sliders beneath it, which are as tall as they need to
/// be up to a share of the height, so the curve they move is always in
/// sight; past that they scroll, and part of a row shows, which says that
/// there are more. The first view in it is the graph, and the second, if
/// there is one, the sliders.
struct GraphOverSliders: Layout {
    /// How many rows the sliders are.
    let rows: Int

    /// The part of the height the sliders take before they scroll, and the
    /// most they take so that part of a row shows.
    static let slidersShare = 0.4
    static let mostShare = 0.6

    /// The height of sliders that need `needed` points in a space `height`
    /// tall.
    static func slidersHeight(needed: Double, rows: Int, in height: Double) -> Double {
        let share = height * slidersShare
        guard needed > share, rows > 0 else { return needed }
        let row = needed / Double(rows)
        // A row and a half, two and a half, and so on: the first past the
        // share, or the one before it where that is too much.
        let past = ((share / row - 0.5).rounded(.up) + 0.5) * row
        if past <= height * mostShare { return min(needed, past) }
        return past - row > row ? past - row : share
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 300))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let graph = subviews.first else { return }
        let sliders = subviews.dropFirst().first
        let needed = sliders?.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height ?? 0
        let height = Self.slidersHeight(needed: needed, rows: rows, in: bounds.height)
        graph.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height - height))
        sliders?.place(
            at: CGPoint(x: bounds.minX, y: bounds.maxY - height),
            proposal: ProposedViewSize(width: bounds.width, height: height))
    }
}
