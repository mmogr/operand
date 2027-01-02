import Editor
import SwiftUI
import Worksheet

/// What the list of lines knows of the edited line's row: how tall it is, how
/// large the list is, whether the lines were taken away from the row since it was
/// last shown, by hand or to another line, and whether a section's title is being
/// typed. It says when the row is shown again as the list has another size or its
/// answer comes, and where.
@MainActor @Observable final class EditedRow {
    /// A line's row and how many points tall it is, with its answer.
    struct Height: Equatable {
        let line: LineID
        let points: Double
        /// How far down what the list scrolls its top is, which is further once a
        /// line above has an answer on a row of its own.
        var top = 0.0
        /// Where in it the caret is, from its top to its foot, in points from the row's
        /// top; `nil` with none.
        var caret: ClosedRange<Double>?

        /// Whether it is where `other` is and as tall, so that its caret alone moved.
        func isWhereItWas(_ other: Self) -> Bool {
            line == other.line && points == other.points && top == other.top
        }

        /// The caret with what is left clear above and beneath it, as far as the row
        /// goes.
        fileprivate var caretToShow: ClosedRange<Double>? {
            caret.map {
                max(0, $0.lowerBound - Self.clear)...min(max(points, $0.upperBound), $0.upperBound + Self.clear)
            }
        }
        private static let clear = 12.0
    }

    var height: Height?
    /// How many points tall the list is.
    private(set) var room: Double
    /// How many points tall it was when no title was being typed.
    private var roomUntyped: Double?
    /// How many points tall it was last with the keypad's room as well, while the
    /// title being typed has been.
    private var roomTyped: Double?
    /// How wide it is, once that is known.
    private var width: Double?
    /// How far down the screen its foot is.
    private var foot = 0.0
    /// Whether the lines were scrolled by hand or sent to another line since the row was
    /// last to be shown. Whoever asked last where the lines are to be has them there.
    private(set) var isAway = false
    /// Where the rows of the list are, by which the list can be put at once.
    @ObservationIgnored weak var places: LinesInPlace?
    /// How tall the lines are together, which says how tall a graph under them is.
    let all = LinesRoom()
    /// How far the lines beside the row have moved for the bubble of tools, up if it
    /// is less than nothing (`BubblePlace.givenWay`).
    var givenWay = 0.0
    /// The line that solves the edited one, a system, while it is what is shown and not that
    /// (`ShowsSolvedLine`).
    var solved: LineID?
    /// The section whose title is being typed.
    private var titled: SectionID?
    /// The section whose title was typed last, until the edited line is to be
    /// shown for another reason than that the keypad comes back.
    private var still: SectionID?

    init(height: Height? = nil, room: Double = 0) {
        (self.height, self.room) = (height, room)
    }

    /// How tall the line before the row is, with a divider between the two, and 0
    /// where there is none or none is drawn.
    var heightBefore: Double {
        guard let height, let top = places?.tops.values.filter({ $0 < height.top }).max() else { return 0 }
        return height.top - top
    }

    /// Where in the list the row of `line` is put: its top at the list's if it
    /// is the taller, so the line that is typed is in view and its answer is
    /// what is cut off, or with its caret at the list's foot where that would be
    /// beneath it, as in the last rows of a brace; and otherwise as near as shows all
    /// of it, which is `nil`.
    func anchor(for line: LineID) -> UnitPoint? {
        guard let height, height.line == line, height.points > seen else { return nil }
        guard let caret = height.caretToShow, caret.upperBound > seen else { return .top }
        return UnitPoint(x: 0.5, y: min(1, (caret.upperBound - seen) / (height.points - seen)))
    }

    /// How far a list that shows what it scrolls from `first` to `last` points down
    /// is to be scrolled for the row to be in view: as little as shows all of it.
    /// One that is the taller is shown from its top, or, where its caret would be
    /// beneath the list then, by as little as shows the caret. Where `onlyCaret`
    /// moved and it is in view, or it went as something was selected, the taller one
    /// stays, so a second tap is where the first was.
    func shift(toShowFrom first: Double, to last: Double, onlyCaret: Bool = false) -> Double {
        guard let height else { return 0 }
        guard height.points > last - first else {
            return height.top < first ? height.top - first : max(0, height.top + height.points - last)
        }
        guard let caret = height.caretToShow else { return onlyCaret ? 0 : height.top - first }
        let (above, beneath) = (height.top + caret.lowerBound - first, height.top + caret.upperBound - last)
        let isBeneathFromTheTop = caret.upperBound > last - first
        guard onlyCaret || isBeneathFromTheTop else { return height.top - first }
        if above >= 0, beneath <= 0 { return 0 }
        return isBeneathFromTheTop ? (above < 0 ? above : beneath) : height.top - first
    }

    /// The title of `section` begins to be typed, or no longer is. A title that
    /// is touched while another is typed can begin before the other ends.
    func title(of section: SectionID, isTyped: Bool) {
        if isTyped {
            (titled, still) = (section, section)
            places?.end(isKept: true)
        } else if titled == section {
            (titled, roomTyped) = (nil, nil)
        }
    }

    /// Whether a list in `phase` is scrolled by hand, and not by the app. A finger
    /// that went down, moved and lifted in one frame, as while the main thread was
    /// held up, is told of only as the list going on by itself after it.
    @available(macOS 15, *)
    static func isByHand(_ phase: ScrollPhase) -> Bool { phase == .interacting || phase == .decelerating }

    /// The lines are scrolled by hand.
    func scrolledByHand() { (isAway, solved) = (true, nil) }

    /// The lines are sent to `line`, as by a tap on its name in Variables, while `editing`
    /// is the edited one. The row can have another height yet to come, for an answer or
    /// for the reader's text size, and that no longer takes the lines back to it.
    func isSent(to line: LineID, editing: LineID) {
        (isAway, solved) = (line != editing, nil)
        places?.end(isKept: false)
    }

    /// A key, a slider or a tap on a line has the edited line shown, so the lines
    /// no longer stay where a title left them.
    func isToBeShown() {
        (isAway, still, solved) = (false, nil, nil)
        places?.end(isKept: false)
    }

    /// The list is `size`, with its top `top` points down the screen, and whether
    /// the row is now shown in it. One of another width is another screen, as when
    /// the phone is opened, and not the keypad that comes back once a title is
    /// typed. One whose top alone has moved has what is said of saving above it, or
    /// no longer has: where the list itself is put, its lines are where they were
    /// on screen and the row is shown through it (`LinesInPlace.stay`), and
    /// otherwise the row is shown unless the lines were scrolled by hand. What the
    /// list was with and without a title typed is then as much shorter or taller,
    /// so as much is left empty beneath the lines as before.
    func isShown(at size: CGSize, from top: Double = 0, in worksheet: Worksheet) -> Bool {
        let isMovedAtItsTop = width == size.width && room != size.height && abs(top + size.height - foot) < 0.1
        if let width, width != size.width { still = nil }
        if isMovedAtItsTop {
            let taller = size.height - room
            (roomUntyped, roomTyped) = (roomUntyped.map { $0 + taller }, roomTyped.map { $0 + taller })
        }
        (room, width, foot) = (size.height, size.width, top + size.height)
        if titled == nil { roomUntyped = room } else if room > roomUntyped ?? room { roomTyped = room }
        if isMovedAtItsTop, isAway || places?.putsItsList == true { return false }
        return isShownAtAnotherHeight(in: worksheet)
    }

    /// Whether a title is being typed. None is once its divider is gone from
    /// `worksheet`, as when it is undone or the worksheet is cleared.
    func isTitleTyped(in worksheet: Worksheet) -> Bool {
        titled.map(worksheet.hasDivider) == true
    }

    /// How much of a list `height` points tall is left empty beneath its lines
    /// while a title is typed: what it has more than before, now that the keypad
    /// is not drawn. The lines can then be no higher and no lower than they could
    /// before, so none moves. A list that is no taller, as the keypad is back,
    /// leaves as much until the title is no longer typed: the system takes the
    /// room away before it makes the list shorter, and lines that fit the taller
    /// one would go to its top.
    func roomToLeave(in height: Double, in worksheet: Worksheet) -> Double {
        guard isTitleTyped(in: worksheet), let roomUntyped else { return 0 }
        return max(0, (height > roomUntyped ? height : roomTyped ?? height) - roomUntyped)
    }

    /// Whether the row is shown when the list has another height. While a title
    /// is typed it is not, as to scroll to the edited line would take away the
    /// field being typed in; nor as the keypad comes back once it is typed, so
    /// the title that was typed stays in view.
    private func isShownAtAnotherHeight(in worksheet: Worksheet) -> Bool {
        !isTitleTyped(in: worksheet) && still.map(worksheet.hasDivider) != true && solved == nil
    }

    /// Whether the row is shown again now that its height and place are not `was`:
    /// if it is the same line's, as when its answer comes or that of a line above
    /// it, the lines were not taken away from it, and they do not stay put for a
    /// title. A caret that moved in a row that has room is in view.
    func isShownAgain(after was: Height?, in worksheet: Worksheet) -> Bool {
        guard isShownAtAnotherHeight(in: worksheet), !isAway, was?.line == height?.line else { return false }
        return !hasOnlyItsCaretMoved(since: was) || isTaller
    }

    /// Whether any of the row is in view, and it is `line`'s. One that is not may not be
    /// drawn, and where it is is then not known.
    func isInView(as line: LineID) -> Bool {
        guard let height, height.line == line, let inView = places?.inView else { return false }
        return height.top + height.points > inView.lowerBound && height.top < inView.upperBound
    }

    /// Whether the row is taller than the list.
    var isTaller: Bool { height.map { $0.points > seen } == true }

    /// How much of the list a line can be seen in: not what its lines fade in.
    private var seen: Double { places?.inView.map { $0.upperBound - $0.lowerBound } ?? room }

    /// Whether the row is where it `was` and as tall, with its caret elsewhere.
    func hasOnlyItsCaretMoved(since was: Height?) -> Bool {
        guard let was, let height else { return false }
        return was != height && height.isWhereItWas(was)
    }
}

/// Scrolls the edited line of a list into view with its answer, as little as
/// shows all of both, and not at all where all of both shows; where there is
/// not room for both, the line, and where a line is itself the taller, as a brace of
/// ten rows is, the row its caret is in. It is done when a key changes the line or a
/// slider begins to, when the list has another size, as once the phone is opened, and
/// when its answer comes and makes the row another height, or that of a line above it
/// moves the row down or up, or its caret moves in a row taller than the list. It is not
/// done as the lines are scrolled, nor for an answer that comes after that, so a line
/// scrolled away stays away; nor while a section's title is typed, nor as the keypad
/// comes back after that, until a key, a slider or a tap on a line. For a row of
/// another height or place it is done through the list itself, at once
/// (`LinesInPlace.show`), and where there is no such list as the rest is. So it
/// is for a list that is shorter or taller at its top alone, as what is said of
/// saving comes above it or goes (`LinesInPlace.stay`).
///
/// It also scrolls the lines to one that is `revealed`, and they stay there as they
/// do where they are scrolled by hand (`EditedRow.isSent`).
struct ShowsEditedRow: ViewModifier {
    let session: Session
    let edited: EditedRow
    let proxy: ScrollViewProxy
    /// A line the lines are to be scrolled to, until they are.
    @Binding var revealed: LineID?
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        content
            .onChange(of: revealed) { _, line in
                guard let line else { return }
                if let row = RowID(of: line, in: session.history.present) {
                    edited.isSent(to: line, editing: session.editing)
                    withAnimation(isStill ? nil : .default) { proxy.scrollTo(row, anchor: .center) }
                }
                revealed = nil
            }
            .onGeometryChange(for: Room.self) {
                Room(size: $0.size, top: $0.frame(in: .global).minY)
            } action: { list in
                if edited.isShown(at: list.size, from: list.top, in: session.history.present) { show() }
            }
            // Another line can hold the same.
            .onChange(of: session.editing) { show() }
            // Once as a slider begins to move it, and not at each value.
            .onChange(of: session.lineEditor.tree) {
                if session.held.moving == nil { show() }
            }
            .onChange(of: session.held.moving) { _, moving in
                if moving == session.editing { show() }
            }
            // Once SwiftUI is done with the change, and whether it is shown is asked
            // then: the lines can have been dragged in between.
            .onChange(of: edited.height) { was, _ in
                Task { showAgain(after: was) }
            }
            #if os(iOS)
                .onScrollPhaseChange { _, phase in
                    if EditedRow.isByHand(phase) { edited.scrolledByHand() }
                }
            #endif
    }

    /// How large the list is, and how far down the screen its top is. One that has
    /// only moved is the same list.
    private struct Room: Equatable {
        let size: CGSize
        let top: Double

        static func == (one: Self, other: Self) -> Bool { one.size == other.size }
    }

    /// Shows the row again now that it is not as it `was`, through the list itself
    /// where it can be put at once (`LinesInPlace.show`).
    private func showAgain(after was: EditedRow.Height?) {
        guard edited.isShownAgain(after: was, in: session.history.present) else { return }
        let onlyCaret = edited.hasOnlyItsCaretMoved(since: was)
        if edited.places?.show(edited, onlyCaret: onlyCaret) != true { show() }
    }

    /// Shows the row, through the list itself where any of it is in view, once SwiftUI
    /// is done with the change. A scroll asked of SwiftUI goes by how tall the row was
    /// as it was asked, and is made after the row was shown at its new height, so a
    /// line that a key made taller than the list was left at its foot.
    private func show() {
        edited.isToBeShown()
        guard let row = RowID(of: session.editing, in: session.history.present) else { return }
        guard edited.isInView(as: row.line) else {
            return proxy.scrollTo(row, anchor: edited.anchor(for: row.line))
        }
        Task { if !edited.isAway { _ = edited.places?.show(edited) } }
    }
}

/// Keeps the lines at the foot of the list, and leaves the room the keypad gave
/// them empty beneath them, as `EditedRow` says, so none moves as a title begins
/// to be typed or no longer is. With the graph above the lines the room has no
/// effect: the system's container makes the rows again as its keyboard rises.
/// Where that keyboard is taller than the keypad, as on a phone opened upright,
/// lines at the foot of the list are higher until it goes.
struct KeepsItsLines: ViewModifier {
    let edited: EditedRow
    let worksheet: Worksheet

    func body(content: Content) -> some View {
        GeometryReader { list in
            content
                .defaultScrollAnchor(.bottom)
                .contentMargins(
                    .bottom, edited.roomToLeave(in: list.size.height, in: worksheet), for: .scrollContent)
        }
    }
}

extension View {
    /// Keeps the height of this row, its place and its caret's in `edited` while it is
    /// `line`'s, the edited one's; `nil` for the row of any other.
    func measured(as line: LineID?, in edited: EditedRow) -> some View {
        backgroundPreferenceValue(CaretBounds.self) { caret in
            Color.clear.onGeometryChange(for: EditedRow.Height?.self) { row in
                line.map {
                    let top = row.frame(in: .named(LinesInPlace.space)).minY
                    let caret = caret.map { row[$0] }.map { Double($0.minY)...Double($0.maxY) }
                    return EditedRow.Height(line: $0, points: row.size.height, top: top, caret: caret)
                }
            } action: { height in
                if let height { edited.height = height }
            }
        }
    }
}
