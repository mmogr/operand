import SwiftUI
import Worksheet

/// Shows the line that solves a system as it is added, and again once its answer comes. It is
/// taller than the system, so in a large text the two do not both fit, and the edited line
/// would be kept in view with the answer beneath the keypad: here the answer is what is in
/// view, until a key, a slider or a touch on a line has the edited one shown, or the lines are
/// scrolled by hand or sent to another line (`EditedRow.solved`). Where both fit both are in view.
struct ShowsSolvedLine: ViewModifier {
    let session: Session
    let edited: EditedRow
    let proxy: ScrollViewProxy
    /// Whether the line, or its answer, has yet to make the lines taller. After that they can
    /// for other reasons, as when its other cases are opened, and the list stays then.
    @State private var isAwaited = false

    func body(content: Content) -> some View {
        content
            .onChange(of: session.solved) { _, line in
                (edited.solved, isAwaited) = (line, true)
                show()
            }
            .onChange(of: isAnswered) { show() }
            // The list has its new height only after its rows are laid out again.
            .onChange(of: edited.all.content) {
                guard isAwaited else { return }
                show()
                if isAnswered != false { isAwaited = false }
            }
    }

    private var isAnswered: Bool? {
        edited.solved.flatMap { session.history.present.line($0) }.map { !$0.state.isWaiting }
    }

    /// Once SwiftUI is done with the change, as for the edited line (`ShowsEditedRow`).
    private func show() {
        Task {
            guard let line = edited.solved, let row = RowID(of: line, in: session.history.present) else { return }
            if edited.places?.show(row) != true { proxy.scrollTo(row, anchor: .bottom) }
        }
    }
}

extension LinesInPlace {
    /// Puts the list where all of `row` is in view, moved as little as does that, or where the
    /// end of it is, which is its answer, if it is the taller. It says whether it could: there
    /// is a list and the row is drawn.
    func show(_ row: RowID) -> Bool {
        #if os(iOS)
            guard let list else { return false }
            list.window?.layoutIfNeeded()
            guard let top = tops[row] else { return false }
            let ends = list.ends
            let foot = tops.values.filter { $0 > top }.min() ?? list.contentSize.height
            let shift = Self.shift(toShow: top...max(top, foot), in: list.inView)
            let offset = min(max(list.contentOffset.y + shift, ends.lowerBound), ends.upperBound)
            if shift != 0 { list.contentOffset.y = offset }
            return true
        #else
            return false
        #endif
    }

    /// How far a list with `inView` in view is to be scrolled for all of `row` to be, or its
    /// end if it is the taller, and then for the same again as often as it is asked.
    nonisolated static func shift(toShow row: ClosedRange<Double>, in inView: ClosedRange<Double>) -> Double {
        let (above, beneath) = (row.lowerBound - inView.lowerBound, row.upperBound - inView.upperBound)
        return beneath > 0 || beneath > above ? beneath : min(0, above)
    }
}
