import SwiftUI

/// The legend's curves in one row that scrolls sideways. Where they do not all fit
/// they are as far apart as leaves one of them cut off at the row's end, so it is
/// seen that there are more, as part of a row says beneath the sliders.
struct LegendRow: Layout {
    /// How wide the part of it in sight is, once that is known.
    let shown: Double?

    /// How far apart they are where they fit.
    static let spacing = 20.0
    /// How near one another and how far apart they can be.
    static let spacings = 10.0...72
    /// How much of the next has to be in sight: its mark, which begins before the fade
    /// at the end of the row.
    static let part = 30.0
    /// How much of one has to be out of sight for its end to fade.
    static let hidden = 6.0

    /// How far apart those of `widths` are in a row `shown` points wide: as near
    /// `spacing` as has part of one in sight. Nothing has where the first alone ends
    /// at the row's end, and they are then as near one another as they can be.
    static func spacing(_ widths: [Double], in shown: Double) -> Double {
        guard widths.reduce(0, +) + spacing * Double(widths.count - 1) > shown else { return spacing }
        // One that starts and does not end in sight is cut off wherever the spacing
        // is between that which starts it early enough and that which ends it so late.
        var best: Double?
        var before = 0.0
        for (gaps, width) in zip(0..., widths) {
            defer { before += width }
            guard gaps > 0 else {
                if width >= shown + hidden { return spacing }
                continue
            }
            let least = max(spacings.lowerBound, (shown + hidden - before - width) / Double(gaps))
            let most = min(spacings.upperBound, (shown - part - before) / Double(gaps))
            guard least <= most else { continue }
            let nearest = min(max(spacing, least), most)
            if best.map({ abs(nearest - spacing) < abs($0 - spacing) }) ?? true { best = nearest }
        }
        return best ?? spacings.lowerBound
    }

    private func spacing(_ sizes: [CGSize]) -> Double {
        shown.map { Self.spacing(sizes.map { Double($0.width) }, in: $0) } ?? Self.spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let gaps = spacing(sizes) * Double(max(0, sizes.count - 1))
        return CGSize(width: sizes.reduce(gaps) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let spacing = spacing(sizes)
        var left = bounds.minX
        for (view, size) in zip(subviews, sizes) {
            view.place(at: CGPoint(x: left, y: bounds.midY), anchor: .leading, proposal: .unspecified)
            left += size.width + spacing
        }
    }
}
