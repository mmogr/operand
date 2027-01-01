import Keypad
import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// A divider is put in by its key, its title is
/// edited in place as one step, and a tap on it folds its section away and
/// unfolds it.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SectionsSessionTests {
    /// `x := 2`, then on a new line the divider key, and `x + 1` typed in the
    /// new section.
    static func divided() throws -> Session {
        try WorksheetSessionTests.pressing(
            ["x", "defined as", "2", "execute", "section divider", "x", "plus", "1"])
    }

    @Test func theDividerKeyStartsASectionWhereTheNamesStartAfresh() async throws {
        let session = try Self.divided()
        await session.settle()
        let sections = session.history.present.sections
        #expect(sections.count == 2 && sections.map(\.lines.count) == [1, 1])
        #expect(session.editing == sections[1].lines[0].id)
        #expect(sections[1].lines[0].state.sentence == "This could not be worked out.")
        session.undo()
        session.undo()
        session.undo()
        session.undo()
        #expect(session.history.present.sections.count == 1)
    }

    @Test func aTitleIsEditedInPlaceAsOneStepAndOneNotAllowedIsRefused() throws {
        let session = try Self.divided()
        let second = session.history.present.sections[1].id
        for title in ["F", "Fo", "For", "Forces"] { session.retitle(second, title) }
        #expect(session.history.present.sections[1].title == "Forces")
        session.retitle(second, "Two\nlines")
        #expect(session.history.present.sections[1].title == "Forces")
        session.undo()
        #expect(session.history.present.sections[1].title.isEmpty)
        session.redo()
        session.press(try LineTests.key("2"))
        session.retitle(second, "Force")
        session.undo()
        #expect(session.history.present.sections[1].title == "Forces")
    }

    @Test func aTapOnTheDividerFoldsTheSectionAndAKeyForALineInItUnfoldsIt() throws {
        let session = try Self.divided()
        let (first, second) = (session.history.present.sections[0].id, session.history.present.sections[1].id)
        session.toggle(first)
        session.toggle(second)
        #expect(session.folding.isFolded(first) && session.folding.isFolded(second))
        session.toggle(first)
        #expect(!session.folding.isFolded(first))
        session.press(try LineTests.key("2"))
        #expect(!session.folding.isFolded(second))
        #expect(DividerRow.folded(1) == "1 line folded" && DividerRow.folded(3) == "3 lines folded")
    }

    /// Of a row 300 points wide: a title that fits, whatever is left of the row, one
    /// that does not, one shorter than the placeholder, and none in larger text,
    /// where the placeholder is wider than the row.
    @Test func aFieldHasRoomBesideATitleThatFitsAndTheRowForOneThatDoesNot() {
        func widths(_ title: Double, placeholder: Double = 126) -> [Double] {
            let widths = TitleRoom.widths(title: title, placeholder: placeholder, room: 300)
            return [widths.taken, widths.drawn]
        }
        #expect(widths(160) == [160, 176])
        #expect(widths(300) == [300, 316])
        #expect(widths(301) == [300, 300])
        #expect(widths(50) == [126, 126])
        #expect(widths(150, placeholder: 370) == [300, 300])
        #expect(widths(370, placeholder: 370) == [300, 300])
    }

    /// Return ends the title and leaves it, at its end and in the middle of it, and
    /// what is pasted on more than one row is one.
    @Test func aTitleIsOneLineOfWhatIsInItsField() {
        #expect(DividerRow.title(typed: "Rent", over: "Ren") == "Rent")
        #expect(DividerRow.title(typed: "", over: "R")?.isEmpty == true)
        #expect(DividerRow.title(typed: "Rents\n", over: "Rents") == nil)
        #expect(DividerRow.title(typed: "Re\nnts", over: "Rents") == nil)
        #expect(DividerRow.title(typed: "\n", over: "") == nil)
        #expect(DividerRow.title(typed: "Rents\nand loans", over: "") == "Rents and loans")
    }

    @Test func theWorksheetRendersWithAFoldedSection() throws {
        let session = try Self.divided()
        session.toggle(session.history.present.sections[0].id)
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
