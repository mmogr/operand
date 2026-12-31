import SwiftUI

/// Where the bubble of tools goes beside the edited line's row: how far down from
/// the row's top, and how much of the row's width it may have.
struct BubblePlace: Equatable {
    let down: Double
    let width: Double
    /// How far the lines on the bubble's side of the row move away from it for the
    /// bubble to have the room: less than nothing for the lines above, which go up,
    /// and more for those beneath, which go down. It is 0 where the bubble is not
    /// next to the row, or is over it, and where so little is left beneath the bubble
    /// that the lines there would go out of view, as a result just asked for.
    let givenWay: Double

    /// The space between the row and the bubble.
    static let gap = 4.0

    /// The place of a bubble `height` points tall beside a row of size `row`, where
    /// the lines' own space is `space` and a phone's folds are `folds`, each in
    /// points from the row's top at its leading edge; `nil` where none of the row is
    /// in the space.
    ///
    /// It is above the row where there is room for it and for the line before the
    /// row, `before` points tall, which goes up for it; or else beneath; or else
    /// above with only the bubble in view. A fold that
    /// crosses from side to side can take the room beside the row, and the
    /// bubble is then past it. A row that leaves room nowhere has the bubble
    /// over its foot or its top: where less of its `caret`, with a gap about it, is
    /// under it, then where less of its `maths` is, and else where there is more room.
    /// So what is typed is in sight, and an answer beneath the maths is what it is
    /// over. A fold that crosses from top to bottom ends the bubble.
    init?(
        beside row: CGSize, maths: ClosedRange<Double>? = nil, caret: ClosedRange<Double>? = nil,
        after before: Double = 0,
        in space: ClosedRange<Double>, folds: [CGRect], height: Double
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
        let isBeforeInView = places[0] - before >= space.lowerBound
        let clear = (isBeforeInView ? nil : isClear(places[1]) ? places[1] : nil) ?? places.first(where: isClear)
        /// How much of `range` a bubble that far down is over.
        func hidden(_ range: ClosedRange<Double>?, _ top: Double) -> Double {
            range.map { max(0, min(top + height, $0.upperBound) - max(top, $0.lowerBound)) } ?? 0
        }
        let (top, foot) = (space.lowerBound, max(space.lowerBound, space.upperBound - height))
        let typed = caret.map { $0.lowerBound - Self.gap...$0.upperBound + Self.gap }
        let moreAtTheTop = [typed, maths].map { hidden($0, top) - hidden($0, foot) }.first { $0 != 0 }
        let hasMoreRoomAbove = -space.lowerBound > space.upperBound - row.height
        let over = moreAtTheTop.map { $0 < 0 } ?? hasMoreRoomAbove ? top : foot
        (down, width) = (clear ?? over, ends.min() ?? row.width)
        let hasRoomBeneath = space.upperBound - places[1] - height >= 2 * height
        givenWay = clear == places[0] ? places[0] : clear == places[1] && hasRoomBeneath ? Self.gap + height : 0
    }
}
