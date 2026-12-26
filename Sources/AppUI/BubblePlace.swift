import SwiftUI

/// Where the bubble of tools goes beside the edited line's row: how far down from
/// the row's top, and how much of the row's width it may have.
struct BubblePlace: Equatable {
    let down: Double
    let width: Double

    /// The space between the row and the bubble.
    static let gap = 4.0

    /// The place of a bubble `height` points tall beside a row of size `row`, where
    /// the lines' own space is `space` and a phone's folds are `folds`, each in
    /// points from the row's top at its leading edge; `nil` where none of the row is
    /// in the space.
    ///
    /// It is above the row where there is room, or else beneath. A fold that
    /// crosses from side to side can take the room beside the row, and the
    /// bubble is then past it. A row that leaves room nowhere has the bubble
    /// over its foot or its top: where less of its `maths` is under it, and else
    /// where there is more room, so that is over an answer beneath the maths. A
    /// fold that crosses from top to bottom ends the bubble.
    init?(
        beside row: CGSize, maths: ClosedRange<Double>? = nil, in space: ClosedRange<Double>, folds: [CGRect],
        height: Double
    ) {
        guard space.lowerBound < row.height, space.upperBound > 0 else { return nil }
        let ends = folds.filter { $0.height > $0.width && $0.minX > 0 && $0.minX < row.width }.map { Double($0.minX) }
        let bands = folds.filter { $0.height <= $0.width }.map { Double($0.minY)...Double($0.maxY) }
        /// Whether a bubble that far down is in the space, and clear of the row
        /// and of the folds.
        func isClear(_ top: Double) -> Bool {
            let foot = top + height
            guard top >= space.lowerBound, foot <= space.upperBound, foot <= 0 || top >= row.height else {
                return false
            }
            return bands.allSatisfy { foot <= $0.lowerBound || top >= $0.upperBound }
        }
        var places = [-Self.gap - height, row.height + Self.gap]
        places += bands.map { $0.lowerBound - height } + bands.map(\.upperBound)
        let clear = places.first(where: isClear)
        /// How much of the maths a bubble that far down is over.
        func hidden(_ top: Double) -> Double {
            maths.map { max(0, min(top + height, $0.upperBound) - max(top, $0.lowerBound)) } ?? 0
        }
        let (top, foot) = (space.lowerBound, max(space.lowerBound, space.upperBound - height))
        let hasMoreRoomAbove = -space.lowerBound > space.upperBound - row.height
        let over =
            hidden(top) == hidden(foot) ? (hasMoreRoomAbove ? top : foot) : hidden(top) < hidden(foot) ? top : foot
        (down, width) = (clear ?? over, ends.min() ?? row.width)
    }
}
