import SwiftUI

/// The graph with its legend beneath it and the sliders beneath that. The
/// sliders are as tall as they need to be up to a share of the height, so the
/// curve they move is always in sight; past that they scroll, and part of a row
/// shows, which says that there are more. The legend is as tall as it needs to
/// be, or has no height where that would leave the graph too little.
/// The first view in it is the graph, the second the legend, and the third, if
/// there is one, the sliders.
struct GraphOverSliders: Layout {
    /// How many rows the sliders are.
    let rows: Int

    /// The part of the height the sliders take before they scroll, and the
    /// most they take so that part of a row shows.
    static let slidersShare = 0.4
    static let mostShare = 0.6
    /// The least height a legend leaves the graph, with the space around its
    /// frame.
    static let leastOverLegend = 140.0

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

    /// The height of a legend that needs `needed` points over sliders `sliders`
    /// tall in a space `height` tall: all of it, or none.
    static func legendHeight(needed: Double, over sliders: Double, in height: Double) -> Double {
        height - sliders - needed >= max(height * (1 - mostShare), leastOverLegend) ? needed : 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 300))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        func needed(_ index: Int) -> Double {
            guard index < subviews.count else { return 0 }
            return subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
        }
        let sliders = Self.slidersHeight(needed: needed(2), rows: rows, in: bounds.height)
        let legend = Self.legendHeight(needed: needed(1), over: sliders, in: bounds.height)
        var top = bounds.minY
        for (view, height) in zip(subviews, [bounds.height - legend - sliders, legend, sliders]) {
            view.place(
                at: CGPoint(x: bounds.minX, y: top), proposal: ProposedViewSize(width: bounds.width, height: height))
            top += height
        }
    }
}
