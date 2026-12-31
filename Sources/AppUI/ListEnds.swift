#if os(iOS)
    import SwiftUI

    /// Where a list is and how far it goes, as `LinesInPlace` puts it.
    extension UIScrollView {
        /// How far down its window its top is.
        var top: Double { convert(bounds.origin, to: nil).y }

        /// How far down it is at its start and at its end.
        var ends: ClosedRange<Double> {
            let start = -adjustedContentInset.top
            return start...max(start, contentSize.height + adjustedContentInset.bottom - bounds.height)
        }

        /// From where to where what it scrolls is in view, in points down that.
        var inView: ClosedRange<Double> {
            let first = contentOffset.y + adjustedContentInset.top
            return first...max(first, contentOffset.y + bounds.height - adjustedContentInset.bottom)
        }

        /// How far short of its end a list at its end can be, in points: what it
        /// scrolls is said to be whole points tall, up to one more than its rows are,
        /// and it is put on whole pixels.
        static let nearItsEnd = 1.5

        /// Whether no finger moves it and it is as far down as it goes, where
        /// `defaultScrollAnchor(.bottom)` keeps a list as what it scrolls gets taller.
        var restsAtItsEnd: Bool {
            !isDragging && !isDecelerating && contentOffset.y > ends.upperBound - Self.nearItsEnd
        }
    }
#endif
