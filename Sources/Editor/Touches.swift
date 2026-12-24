import SwiftUI

/// The touches on an expression that what can be lifted waits for. A change of
/// that makes the expression's view anew, and a finger that is down on the old
/// one is lost, so the line is lifted as it was before the touch until the
/// touch, and any second tap, is over.
///
/// It is an object, and not values of the view's own, as a touch and what it
/// changes in the worksheet have to be seen by the same draw. SwiftUI draws the
/// worksheet's change before it gives a view its new values, and the view was
/// made anew in between.
@MainActor
@Observable
final class Touches {
    /// The last tap, while a second could follow it.
    var tap: LastTap?
    /// While a long press or a drag selects, what a long press lifted when it
    /// began.
    private var selecting: Selecting?

    private struct Selecting {
        let lifted: LiftedLine?
    }

    /// What a long press lifts now, where it would lift `line` with no touch.
    func lifted(given line: LiftedLine?) -> LiftedLine? {
        if let selecting { selecting.lifted } else if let tap { tap.lifted } else { line }
    }

    /// A long press or a drag begins to select, or is over.
    func isSelecting(_ selects: Bool, given line: LiftedLine?) {
        selecting = selects ? selecting ?? Selecting(lifted: lifted(given: line)) : nil
    }

    /// Keeps a tap at `time`, number `count` of its run, and gives whether it
    /// is the second of a double tap, which none is unless a double tap
    /// `selects`.
    func tapped(at time: ContinuousClock.Instant, count: Int, given line: LiftedLine?, selects: Bool) -> Bool {
        let isSecond = selects && tap?.isFollowed(at: time, count: count) == true
        tap = LastTap(time: time, isSecond: isSecond, lifted: lifted(given: line))
        return isSecond
    }
}
