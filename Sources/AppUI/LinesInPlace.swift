import SwiftUI

/// Where each line's row is in the list, so the lines on screen can stay in their
/// places as an answer makes a row another height. A list at rest at its end is
/// kept there by `defaultScrollAnchor(.bottom)`. One scrolled away from it would
/// stay as far down as it was, so what is on screen would move by what the rows
/// above it grow or shrink, and could be at the end again as the list gets shorter.
///
/// It also has a drag move the lines as far as the finger has moved, the edited
/// line shown again at once, and every line stay where it is on screen as the
/// list's own top moves (`begin(dragging:of:whileShowing:)`, `show(_:)`,
/// `stay(whileShowing:_:)`). The app is told of a finger, of an answer and of
/// what SwiftUI has laid out in no fixed order, and where it was held up it is
/// told of all three together, so a drag's beginning sees to what is left of the
/// answers before it, through the list itself.
///
/// It relies on the scroll view SwiftUI makes for a `ScrollView` being a
/// `UIScrollView` above the lines, and on its `contentOffset` moving them. Where there
/// is none it does nothing, and SwiftUI scrolls to the edited line.
@MainActor final class LinesInPlace {
    /// The name of the space the rows are measured in: a constant of no actor,
    /// as SwiftUI may measure a row off the main one.
    nonisolated static let space = "lines"
    /// How far a finger moves before the system takes it for a drag, in points.
    static let slack = 10.0
    /// The top of each row that is drawn, in points from the top of what the list scrolls.
    private(set) var tops: [RowID: Double] = [:]
    /// The row that was kept in its place last.
    private var kept: Kept?
    /// How far down the list was, at rest at its end, as what it scrolls last got
    /// another height. A list that is still as far down has not been put at its end
    /// again since: SwiftUI does that a little after it lays the rows out.
    private var rested: Double?
    #if os(iOS)
        /// The list, which `ListFinder` finds.
        weak var list: UIScrollView? {
            didSet {
                sizes = list?.observe(\.contentSize, options: [.old]) { [weak self] _, change in
                    MainActor.assumeIsolated { self?.sized(from: (change.oldValue?.height).map(Double.init)) }
                }
            }
        }
        private var sizes: NSKeyValueObservation?
        private let end = KeptAtItsEnd()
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

    /// Whether a change of the list's rows, `was` until now, to fewer `rows` leaves
    /// none from the first that is drawn on: all it has left are above what was on
    /// screen, or new.
    func losesAllDrawn(of was: [RowID], leaving rows: [RowID]) -> Bool {
        guard rows.count < was.count, let first = was.firstIndex(where: { tops[$0] != nil }) else { return false }
        return Set(was[first...]).isDisjoint(with: rows)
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

    /// How far the lines are moved at once as a drag of them begins, for them to have
    /// moved as far as the finger has since it went down, `moved` points, less the
    /// `slack`; the system has moved them `translated` points of that. It counts a
    /// drag from 10 points past where the finger went down only where it is told of
    /// the finger there and takes the drag up at once. Otherwise it counts from where
    /// the finger is by then, which in an app that was held up is as far as it moved
    /// meanwhile, and for a drag that was over by then is all of it.
    static func madeUp(of moved: Double, less translated: Double) -> Double {
        if moved > slack { return max(0, moved - slack - translated) }
        return moved < -slack ? min(0, moved + slack - translated) : 0
    }

    /// Does `change`, which takes in an answer. Where the lines were scrolled by hand
    /// since `edited` was last shown, the first row on screen is put back in its
    /// place before anything is drawn. A list the finger has let go of goes on
    /// scrolling, and one at rest at its end is left to SwiftUI, which lays the
    /// answer out and puts the list at its end in its own time.
    func keep(whileShowing edited: EditedRow, _ change: () -> Void) {
        #if os(iOS)
            guard let list else { return change() }
            if list.isDragging || list.isDecelerating { edited.scrolledByHand() }
            guard edited.isScrolledByHand else { return change() }
            // The system puts right the heights it guessed for rows it had not
            // drawn, and how far down the list is only after that. The place is
            // read once it has done both.
            layOut()
            let was = list.contentOffset.y
            guard !rests(list), let row = rowToStay(from: was, pixel: 1 / list.traitCollection.displayScale)
            else { return change() }
            change()
            layOut(keeping: row)
            leave(row, at: list.contentOffset.y)
        #else
            change()
        #endif
    }

    /// Whether the row `edited` has is in view in a list at rest at its end with a row
    /// beneath it. SwiftUI keeps such a list at its end, so an answer that makes a row
    /// beneath taller, as one of many solutions, would push the edited line out at the
    /// top, and it is to be shown again.
    func canLose(_ edited: EditedRow) -> Bool {
        #if os(iOS)
            guard let list, let row = edited.height, tops.values.contains(where: { $0 > row.top }), rests(list)
            else { return false }
            let insets = list.adjustedContentInset
            let first = list.contentOffset.y + insets.top
            return edited.shift(toShowFrom: first, to: first + list.bounds.height - insets.top - insets.bottom) == 0
        #else
            return false
        #endif
    }

    /// Does `change`, which takes in an answer, for a list that `canLose` the edited line.
    /// The list is at its end again, or as near it as leaves the whole of the edited
    /// line's row in view. A lazy stack that was put at its end does not say where a row
    /// it no longer draws is, so the list is first put where it was.
    func keepInView(_ edited: EditedRow, _ change: () -> Void) {
        #if os(iOS)
            guard let list else { return change() }
            let was = list.contentOffset.y
            change()
            list.window?.layoutIfNeeded()
            list.contentOffset.y = min(was, list.ends.upperBound)
            list.window?.layoutIfNeeded()
            guard let row = edited.height else { return }
            list.contentOffset.y = max(list.ends.lowerBound, min(row.top, list.ends.upperBound))
            // The row its caret is in, where the edited line's is taller than the list.
            _ = show(edited)
        #else
            change()
        #endif
    }

    /// Does `change`, which puts what is said of saving above the list or takes it
    /// away, so that the list's own top is further down the screen or further up.
    /// Every line is then where it was on screen, as far as the list goes, whether
    /// or not the lines were scrolled by hand, and a list at its end is at its end:
    /// what the list scrolls is as it was, so the list is as much further down it as
    /// its top moved. It is laid out here, before anything is drawn, and SwiftUI is
    /// not asked to scroll to the edited line (`EditedRow.isShown`): it scrolls
    /// from where the list was before the system had put it for its new top, which
    /// left a list at its end 16.7 points short of it as the sentence went.
    func stay(whileShowing edited: EditedRow, _ change: () -> Void) {
        #if os(iOS)
            guard let list else { return change() }
            if list.isDragging || list.isDecelerating { edited.scrolledByHand() }
            layOut()
            let (was, top) = (list.contentOffset.y, list.top)
            change()
            list.window?.layoutIfNeeded()
            let (now, ends) = (list.contentOffset.y, list.ends)
            let offset = min(max(was + list.top - top, ends.lowerBound), ends.upperBound)
            if abs(offset - now) > 0.5 || !ends.contains(now) { list.contentOffset.y = offset }
        #else
            change()
        #endif
    }

    /// Whether a list that is at rest at its end now `isKept` there as the system's
    /// keyboard goes: one a title is typed in, until it is to show a line.
    func end(isKept: Bool) {
        #if os(iOS)
            if isKept, let list, rests(list) { end.hold(list) } else { end.letGo() }
        #endif
    }

    /// Whether there is a list to put, which `stay` and `show(_:)` then do.
    var putsItsList: Bool {
        #if os(iOS)
            list != nil
        #else
            false
        #endif
    }

    /// Puts the list where the row `edited` has is in view again (`EditedRow.shift`),
    /// once what is waiting to be drawn is laid out, and says whether there is a list
    /// to put. A scroll asked of SwiftUI is made a frame or two later, and by then
    /// the lines can have been dragged away, which it would undo. `onlyCaret` says that
    /// the row is as it was but for its caret.
    func show(_ edited: EditedRow, onlyCaret: Bool = false) -> Bool {
        #if os(iOS)
            guard let list else { return false }
            layOut(atItsEnd: rests(list))
            let (now, insets, ends) = (list.contentOffset.y, list.adjustedContentInset, list.ends)
            let shift = edited.shift(
                toShowFrom: now + insets.top, to: now + list.bounds.height - insets.bottom, onlyCaret: onlyCaret)
            if shift != 0 { list.contentOffset.y = min(max(now + shift, ends.lowerBound), ends.upperBound) }
            return true
        #else
            return false
        #endif
    }

    #if os(iOS)
        /// What the list scrolls was `height` points tall until now. A list that was
        /// at rest at its end is noted, by how far down it is.
        private func sized(from height: Double?) {
            guard let list, let height, height != list.contentSize.height, !list.isDragging, !list.isDecelerating
            else { return }
            let end = height + list.adjustedContentInset.bottom - list.bounds.height
            if list.contentOffset.y > end - UIScrollView.nearItsEnd { rested = list.contentOffset.y }
        }

        /// Whether the list is at rest at its end, or where it was at rest at its end
        /// before its rows got another height and before a drag moved it `translated`
        /// points: then it is to be at its end, and has not been put there yet.
        private func rests(_ list: UIScrollView, before translated: Double = 0) -> Bool {
            list.restsAtItsEnd || rested.map { abs(list.contentOffset.y + translated - $0) < 1 } == true
        }

        /// A finger begins to drag the list, `moved` points down from where it went
        /// down, of which the system has moved the lines `translated`. The lines are
        /// scrolled by hand from here on. What is waiting to be drawn is laid out
        /// first, as laid out after the drag began the rows above would move the
        /// lines: with the list at its end, if it rested there as its rows got taller
        /// and has not been put there since, and otherwise with the first row on
        /// screen in its place. Then the lines move by what the drag did not
        /// (`madeUp`), and by what it did where the list was put at its end, as far
        /// as the list goes.
        func begin(dragging moved: Double, of translated: Double, whileShowing edited: EditedRow) {
            guard let list else { return }
            edited.scrolledByHand()
            let rested = rests(list, before: translated)
            self.rested = nil
            let row = rested ? nil : rowToStay(from: list.contentOffset.y, pixel: 1 / list.traitCollection.displayScale)
            let isPut = layOut(keeping: row, atItsEnd: rested) && rested
            if let row { leave(row, at: list.contentOffset.y) }
            let (now, ends) = (list.contentOffset.y, list.ends)
            let due = Self.madeUp(of: moved, less: translated) + (isPut ? translated : 0)
            let offset = min(max(now - due, ends.lowerBound), ends.upperBound)
            if ends.contains(now), offset != now { list.contentOffset.y = offset }
        }

        /// Lays out what is waiting to be drawn, with `row` at its place, if one is to
        /// stay, or the list `atItsEnd`, and says whether it put the list anywhere.
        /// The system can leave a list that has got shorter past its end, if only by
        /// a third of a point, and then moves it by less than the finger moves, or
        /// ends its glide. One that was past an end before is left to go back.
        @discardableResult
        private func layOut(keeping row: Kept? = nil, atItsEnd rests: Bool = false) -> Bool {
            guard let list else { return false }
            let (was, ends) = (list.contentOffset.y, list.ends)
            list.window?.layoutIfNeeded()
            guard was > ends.lowerBound - 1, was < ends.upperBound + 1 else { return false }
            let now = list.contentOffset.y
            let kept = Self.offset(now, keeping: row?.place, of: row.flatMap { tops[$0.row] }, in: list.ends)
            let offset = rests ? list.ends.upperBound : kept
            guard abs(offset - now) > 0.5 || !list.ends.contains(now) else { return false }
            list.contentOffset.y = offset
            return true
        }
    #endif
}

#if os(iOS)
    extension UIScrollView {
        /// How far down its window its top is.
        fileprivate var top: Double { convert(bounds.origin, to: nil).y }

        /// How far down it is at its start and at its end.
        fileprivate var ends: ClosedRange<Double> {
            let start = -adjustedContentInset.top
            return start...max(start, contentSize.height + adjustedContentInset.bottom - bounds.height)
        }

        /// How far short of its end a list at its end can be, in points: what it
        /// scrolls is said to be whole points tall, up to one more than its rows are,
        /// and it is put on whole pixels.
        fileprivate static let nearItsEnd = 1.5

        /// Whether no finger moves it and it is as far down as it goes, where
        /// `defaultScrollAnchor(.bottom)` keeps a list as what it scrolls gets taller.
        fileprivate var restsAtItsEnd: Bool {
            !isDragging && !isDecelerating && contentOffset.y > ends.upperBound - Self.nearItsEnd
        }
    }
#endif

extension EnvironmentValues {
    /// Where the rows of the list a view is in are.
    @Entry fileprivate var places: LinesInPlace?
}

/// The lines of the list, which stay in their places, where they were scrolled by
/// hand, as an answer comes to `session`, and where they are on screen as what is
/// said of saving comes above the list or goes, when the edited line is shown
/// again as it is for an answer. A list that is made again, as when the phone is
/// opened with the graph shown, has places of its own.
///
/// The rows are made again, with places of their own, once none is left from the
/// first that is drawn on, as when the worksheet is cleared
/// (`LinesInPlace.losesAllDrawn(of:leaving:)`). A lazy stack that lost them all could
/// draw none of the rows it had then, whatever was typed: it had their height, and the
/// list was where it should be.
struct KeepsPlaces: ViewModifier {
    let session: Session
    let edited: EditedRow
    @State private var places = LinesInPlace()

    func body(content: Content) -> some View {
        content
            .coordinateSpace(.named(LinesInPlace.space))
            .environment(\.places, places)
            #if os(iOS)
                .background { ListFinder(places: places, edited: edited) }
            #endif
            .onAppear {
                takeInAnswers()
                takeInSaving()
                edited.places = places
            }
            .id(ObjectIdentifier(places))
            .onChange(of: RowID.shown(of: session.history.present, session.folding)) { was, rows in
                if places.losesAllDrawn(of: was, leaving: rows) { places = LinesInPlace() }
            }
    }

    /// Has an answer taken in with the lines that were scrolled by hand in their places,
    /// and otherwise with the edited line in view, if it was, whichever line it is of.
    private func takeInAnswers() {
        session.takingIn = { [places, edited, weak session] in
            if places.canLose(edited), let session,
                edited.isShownAgain(after: edited.height, in: session.history.present)
            {
                places.keepInView(edited, $0)
            } else {
                places.keep(whileShowing: edited, $0)
            }
        }
    }

    /// Has what is said of saving taken in with every line where it is on screen,
    /// and the edited line shown again after it, as it is for an answer.
    private func takeInSaving() {
        session.takingInSaving = { [places, edited, weak session] in
            places.stay(whileShowing: edited, $0)
            guard let session, edited.isShownAgain(after: edited.height, in: session.history.present) else { return }
            _ = places.show(edited)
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
