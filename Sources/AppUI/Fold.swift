import SwiftUI

/// Where a phone that opens has its fold, as the system reports it: a band no
/// control is to be on, whether the phone is flat or half open.
enum Fold {
    /// The part of `space`, from its leading edge, that a fold crosses from top
    /// to bottom, or `nil` with none, or one that crosses from side to side.
    static func across(_ space: GeometryProxy) -> ClosedRange<Double>? {
        across(space.size, frames: frames(in: space))
    }

    /// The bands of the folds in `space`, whichever way they cross it.
    static func frames(in space: GeometryProxy) -> [CGRect] {
        #if os(iOS)
            space.reservedRegions(kind: .division, options: .includeInactive).map(\.frame)
        #else
            []
        #endif
    }

    /// As `across(_:)`, of a space `size` in which the folds have `frames`.
    static func across(_ size: CGSize, frames: [CGRect]) -> ClosedRange<Double>? {
        frames.first { $0.minX > 0 && $0.maxX < size.width && $0.height > $0.width }.map { $0.minX...$0.maxX }
    }
}
