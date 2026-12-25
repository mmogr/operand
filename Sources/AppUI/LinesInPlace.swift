import SwiftUI

/// Where each line's row is in the list, so the lines on screen can stay in their
/// places as an answer makes a row another height. A list at rest at its end is
/// kept there by `defaultScrollAnchor(.bottom)`. One that was scrolled away from
/// it would stay as far down as it was, so what is on screen would move by what
/// the rows above it grow or shrink, and in a list that gets shorter it could be
/// at the end again.
///
/// It relies on the scroll view SwiftUI makes for a `ScrollView` being a
/// `UIScrollView` above the lines, and on that view's `contentOffset` moving them.
/// Where no such view is found it does nothing, and answers are taken in as they
/// come.
@MainActor final class LinesInPlace {
    static let space = "lines"
    /// The top of each row that is drawn, in points from the top of what the list scrolls.
    private(set) var tops: [RowID: Double] = [:]
    /// The row that was kept in its place last.
    private var kept: Kept?
    #if os(iOS)
        fileprivate weak var list: UIScrollView?
    #endif

    /// The row's top is at `top`, or the row is no longer drawn.
    func place(_ row: RowID, at top: Double?) { tops[row] = top }

    /// A row that stays, in points beneath the list's top: where it is to be, and
    /// where it was left, which is as near as whole pixels let it be.
    struct Kept: Equatable {
        let row: RowID
        let place: Double
        var left: Double
    }

    /// The first row that begins at `offset` or beneath it.
    func topRow(from offset: Double) -> RowID? {
        tops.filter { $0.value >= offset }.min { $0.value < $1.value }?.key
    }

    /// The row that is to stay in a list `offset` points down, where a pixel is
    /// `pixel` points: the first that is drawn whole. For the next answers it is
    /// the same one, at the same place, for as long as it is where it was left. A
    /// row at the list's top edge can be left a little above it by one answer and a
    /// little beneath it by the next, so to look for the first at each of them would
    /// find now it and now the one after it, and what is on screen would move by all
    /// that the row grows.
    func rowToStay(from offset: Double, pixel: Double) -> Kept? {
        if let kept, let top = tops[kept.row], abs(top - offset - kept.left) < pixel / 2 { return kept }
        guard let row = topRow(from: offset - pixel / 2), let top = tops[row] else { return nil }
        return Kept(row: row, place: top - offset, left: top - offset)
    }

    /// The list was left `offset` points down for `row` to be at its place.
    func leave(_ row: Kept, at offset: Double) {
        kept = row
        if let top = tops[row.row] { kept?.left = top - offset }
    }

    /// How far down the list is to be once it is laid out again: from `offset`, so
    /// that the row now at `top` is again `place` points beneath the list's top, if
    /// it is to stay, and no further than the list's `ends`.
    static func offset(
        _ offset: Double, keeping place: Double?, of top: Double?, in ends: ClosedRange<Double>
    ) -> Double {
        let kept = if let place, let top { top - place } else { offset }
        return min(max(kept, ends.lowerBound), ends.upperBound)
    }

    /// Does `change`, which takes in an answer, and where the lines were scrolled by
    /// hand since `edited` was last shown puts the first row on screen back in its
    /// place before anything is drawn. A list the finger has let go of goes on
    /// scrolling, and one at rest at its end stays at its end.
    func keep(whileShowing edited: EditedRow, _ change: () -> Void) {
        #if os(iOS)
            guard let list else { return change() }
            let isMoving = list.isDragging || list.isDecelerating
            if isMoving { edited.scrolledByHand() }
            guard edited.isScrolledByHand else { return change() }
            // The system puts right the heights it guessed for rows it had not
            // drawn, and how far down the list is only after that. The place is
            // read once it has done both.
            layOut()
            let was = list.contentOffset.y
            guard isMoving || was < list.ends.upperBound - 1,
                let row = rowToStay(from: was, pixel: 1 / list.traitCollection.displayScale)
            else { return change() }
            change()
            layOut(keeping: row)
            leave(row, at: list.contentOffset.y)
        #else
            change()
        #endif
    }

    #if os(iOS)
        /// Lays out what is waiting to be drawn, with `row` at its place, if one is to
        /// stay. The system can leave a list that has got shorter past its end, if
        /// only by a third of a point, and then moves it by less than the finger moves,
        /// or ends its glide. One that was past an end before is left to go back.
        private func layOut(keeping row: Kept? = nil) {
            guard let list else { return }
            let (was, ends) = (list.contentOffset.y, list.ends)
            list.window?.layoutIfNeeded()
            guard was > ends.lowerBound - 1, was < ends.upperBound + 1 else { return }
            let now = list.contentOffset.y
            let offset = Self.offset(now, keeping: row?.place, of: row.flatMap { tops[$0.row] }, in: list.ends)
            if abs(offset - now) > 0.5 || !list.ends.contains(now) { list.contentOffset.y = offset }
        }
    #endif
}

#if os(iOS)
    extension UIScrollView {
        /// How far down it is at its start and at its end.
        fileprivate var ends: ClosedRange<Double> {
            let start = -adjustedContentInset.top
            return start...max(start, contentSize.height + adjustedContentInset.bottom - bounds.height)
        }
    }

    /// Finds the list it is in for `LinesInPlace`.
    private struct ListFinder: UIViewRepresentable {
        let places: LinesInPlace

        func makeUIView(context: Context) -> Finder { Finder(places) }
        func updateUIView(_ view: Finder, context: Context) {}

        final class Finder: UIView {
            private let places: LinesInPlace

            init(_ places: LinesInPlace) {
                self.places = places
                super.init(frame: .zero)
                isUserInteractionEnabled = false
            }

            required init?(coder: NSCoder) { nil }

            override func didMoveToWindow() {
                super.didMoveToWindow()
                var above = superview
                while let view = above, !(view is UIScrollView) { above = view.superview }
                places.list = above as? UIScrollView
            }
        }
    }
#endif

extension EnvironmentValues {
    /// Where the rows of the list a view is in are.
    @Entry fileprivate var places: LinesInPlace?
}

/// The lines of the list, which stay in their places, where they were scrolled by
/// hand, as an answer comes to `session`. A list that is made again, as when the
/// phone is opened with the graph shown, has places of its own.
struct KeepsPlaces: ViewModifier {
    let session: Session
    let edited: EditedRow
    @State private var places = LinesInPlace()

    func body(content: Content) -> some View {
        content
            .coordinateSpace(.named(LinesInPlace.space))
            .environment(\.places, places)
            #if os(iOS)
                .background { ListFinder(places: places) }
            #endif
            .onAppear {
                session.takingIn = { [places, edited] in places.keep(whileShowing: edited, $0) }
            }
    }
}

/// The row a list scrolls to as `row`, whose place the list knows.
struct Placed: ViewModifier {
    let row: RowID
    @Environment(\.places) private var places

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Double.self) {
                $0.frame(in: .named(LinesInPlace.space)).minY
            } action: { top in
                places?.place(row, at: top)
            }
            .onDisappear { places?.place(row, at: nil) }
            .id(row)
    }
}
