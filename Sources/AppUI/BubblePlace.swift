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
    /// over its foot, or over its top where there is more room above. One that
    /// crosses from top to bottom ends the bubble.
    init?(beside row: CGSize, in space: ClosedRange<Double>, folds: [CGRect], height: Double) {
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
        let hasMoreRoomAbove = -space.lowerBound > space.upperBound - row.height
        let over = hasMoreRoomAbove ? space.lowerBound : max(space.lowerBound, space.upperBound - height)
        (down, width) = (clear ?? over, ends.min() ?? row.width)
    }
}
