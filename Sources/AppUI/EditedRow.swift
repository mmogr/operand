import SwiftUI
import Worksheet

/// What the list of lines knows of the edited line's row: how tall it is, how
/// tall the list is, whether the lines were scrolled by hand since the row was
/// last shown, and whether a section's title is being typed. It says when the
/// row is shown again as the list has another size or its answer comes, and
/// where.
@MainActor @Observable final class EditedRow {
    /// A line's row and how many points tall it is, with its answer.
    struct Height: Equatable {
        let line: LineID
        let points: Double
    }

    var height: Height?
    /// How many points tall the list is.
    var room: Double
    var isScrolledByHand = false
    /// The section whose title is being typed.
    private var titled: SectionID?

    init(height: Height? = nil, room: Double = 0) {
        (self.height, self.room) = (height, room)
    }

    /// Where in the list the row of `line` is put: its top at the list's if it
    /// is the taller, so the line that is typed is in view and its answer is
    /// what is cut off, and otherwise as near as shows all of it, which is
    /// `nil`.
    func anchor(for line: LineID) -> UnitPoint? {
        guard let height, height.line == line, height.points > room else { return nil }
        return .top
    }

    /// The title of `section` begins to be typed, or no longer is. A title that
    /// is touched while another is typed can begin before the other ends.
    func title(of section: SectionID, isTyped: Bool) {
        if isTyped { titled = section } else if titled == section { titled = nil }
    }

    /// Whether a title is being typed. None is once its divider is gone from
    /// `worksheet`, as when it is undone or the worksheet is cleared.
    func isTitleTyped(in worksheet: Worksheet) -> Bool {
        titled.map(worksheet.hasDivider) == true
    }

    /// Whether the row is shown when the list has another size. While a title
    /// is typed it is not, as the system's keyboard made the list shorter, and
    /// to scroll to the edited line would take away the field being typed in.
    func isShownAtAnotherSize(in worksheet: Worksheet) -> Bool { !isTitleTyped(in: worksheet) }

    /// Whether the row is shown again now that its height is not `was`: if it
    /// is the same line's, as when its answer comes, the lines were not
    /// scrolled away from it by hand, and no title is being typed.
    func isShownAgain(after was: Height?, in worksheet: Worksheet) -> Bool {
        isShownAtAnotherSize(in: worksheet) && !isScrolledByHand && was?.line == height?.line
    }
}

/// Scrolls the edited line of a list into view with its answer, as little as
/// shows all of both, and not at all where all of both shows; where there is
/// not room for both, the line. It is done when a key changes the line or a
/// slider begins to, when
/// the list has another size, as once the phone is opened, and when the
/// answer comes and makes the row another height. It is not done as the lines
/// are scrolled, nor for an answer that comes after that, so a line scrolled
/// away stays away; and while a section's title is typed only a key does it.
struct ShowsEditedRow: ViewModifier {
    let session: Session
    let edited: EditedRow
    let proxy: ScrollViewProxy

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) {
                $0.size
            } action: { size in
                edited.room = size.height
                if edited.isShownAtAnotherSize(in: session.history.present) { show() }
            }
            // Once as a slider begins to move it, and not at each value.
            .onChange(of: session.lineEditor.tree) {
                if session.held.moving == nil { show() }
            }
            .onChange(of: session.held.moving) { _, moving in
                if moving == session.editing { show() }
            }
            .onChange(of: edited.height) { was, _ in
                if edited.isShownAgain(after: was, in: session.history.present) { show() }
            }
            #if os(iOS)
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting { edited.isScrolledByHand = true }
                }
            #endif
    }

    private func show() {
        edited.isScrolledByHand = false
        guard let row = RowID(of: session.editing, in: session.history.present) else { return }
        proxy.scrollTo(row, anchor: edited.anchor(for: row.line))
    }
}

extension View {
    /// Keeps the height of this row in `edited` while it is `line`'s, the
    /// edited one's; `nil` for the row of any other.
    func measured(as line: LineID?, in edited: EditedRow) -> some View {
        onGeometryChange(for: Double?.self) {
            line == nil ? nil : $0.size.height
        } action: { points in
            if let line, let points { edited.height = EditedRow.Height(line: line, points: points) }
        }
    }
}
