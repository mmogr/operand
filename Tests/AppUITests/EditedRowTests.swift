import SwiftUI
import Testing
import Worksheet

@testable import AppUI

/// Where the edited line's row is brought into view, and when it is again as
/// its answer comes.
@MainActor
struct EditedRowTests {
    private let line = Worksheet.started.sections[0].lines[0].id

    private func edited(_ points: Double) -> EditedRow {
        EditedRow(height: EditedRow.Height(line: line, points: points), room: 200)
    }

    @Test func aRowTallerThanTheListIsShownFromItsTop() {
        #expect(EditedRow(room: 200).anchor(for: line) == nil)
        #expect(edited(200).anchor(for: line) == nil)
        #expect(edited(201).anchor(for: line) == .top)
    }

    /// A row 50 points tall, 300 points down what a list scrolls.
    @Test func aRowIsShownAgainByAsLittleAsShowsAllOfItAndFromItsTopWhereItIsTheTaller() {
        let row = EditedRow(height: EditedRow.Height(line: line, points: 50, top: 300), room: 200)
        #expect(row.shift(toShowFrom: 250, to: 450) == 0 && row.shift(toShowFrom: 300, to: 350) == 0)
        #expect(row.shift(toShowFrom: 320, to: 520) == -20, "Its top is cut off")
        #expect(row.shift(toShowFrom: 100, to: 310) == 40, "Its foot is cut off")
        #expect(row.shift(toShowFrom: 310, to: 350) == -10 && row.shift(toShowFrom: 280, to: 320) == 20)
        #expect(EditedRow(room: 200).shift(toShowFrom: 0, to: 200) == 0, "No row is measured yet")
    }

    /// A brace of ten rows, 400 points tall and 100 points down, in a list of 200: the
    /// row its caret is in is in view, 12 points clear of the list's edges.
    @Test func aRowTallerThanTheListIsShownWhereItsCaretIs() {
        func brace(_ caret: ClosedRange<Double>) -> EditedRow {
            EditedRow(height: EditedRow.Height(line: line, points: 400, top: 100, caret: caret), room: 200)
        }
        let (second, seventh, last) = (brace(50...80), brace(250...280), brace(365...395))
        #expect(second.anchor(for: line) == .top && second.shift(toShowFrom: 300, to: 500) == -200)
        #expect(seventh.anchor(for: line) == UnitPoint(x: 0.5, y: 92.0 / 200))
        #expect(last.anchor(for: line) == UnitPoint(x: 0.5, y: 1), "No further than the row's foot")
        #expect(seventh.shift(toShowFrom: 100, to: 300) == 92 && last.shift(toShowFrom: 100, to: 300) == 200)
        #expect(seventh.shift(toShowFrom: 200, to: 400) == 0 && seventh.shift(toShowFrom: 360, to: 560) == -22)
        // A tap in what is in view leaves it there, and a move out of view does not.
        #expect(second.shift(toShowFrom: 120, to: 320, onlyCaret: true) == 0)
        #expect(second.shift(toShowFrom: 300, to: 500, onlyCaret: true) == -200)
        // Nor does a selection, which has no caret, move it.
        let selected = EditedRow(height: EditedRow.Height(line: line, points: 400, top: 100), room: 200)
        #expect(selected.shift(toShowFrom: 192, to: 392, onlyCaret: true) == 0)
    }

    @Test func aCaretThatMovesInARowThatHasRoomScrollsNothing() {
        func row(_ points: Double, _ caret: ClosedRange<Double>) -> EditedRow {
            EditedRow(height: EditedRow.Height(line: line, points: points, caret: caret), room: 200)
        }
        let worksheet = Worksheet.started
        #expect(!row(50, 0...20).isShownAgain(after: row(50, 30...50).height, in: worksheet))
        #expect(row(400, 0...20).isShownAgain(after: row(400, 30...50).height, in: worksheet))
        #expect(row(50, 0...20).isShownAgain(after: row(60, 30...50).height, in: worksheet))
    }

    @Test func aRowOfAnotherHeightIsShownAgainUnlessTheLinesWereScrolledByHand() {
        let (now, worksheet) = (edited(50), Worksheet.started)
        #expect(now.isShownAgain(after: edited(20).height, in: worksheet))
        #expect(now.isShownAgain(after: edited(80).height, in: worksheet))
        #expect(!now.isShownAgain(after: nil, in: worksheet), "A line tapped to be edited is not moved")
        let higher = EditedRow.Height(line: line, points: 50, top: -30)
        #expect(now.isShownAgain(after: higher, in: worksheet), "A line above it grew")
        now.scrolledByHand()
        #expect(!now.isShownAgain(after: higher, in: worksheet), "It came back though it was scrolled away")
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet))
    }

    /// A name tapped in Variables as the edited row has another height yet to come, which
    /// the change of a text size can leave until then.
    @Test func whoeverAskedLastWhereTheLinesAreToBeHasThemThere() {
        let (now, worksheet, other) = (edited(50), Worksheet.started, LineID(line.value + 1))
        now.isToBeShown()
        now.isSent(to: other, editing: line)
        #expect(now.isAway, "What was asked before the tap is still to be done")
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet), "The lines went back to the edited one")
        now.isToBeShown()
        #expect(!now.isAway && now.isShownAgain(after: edited(20).height, in: worksheet), "A key did not show it")
        now.scrolledByHand()
        now.isSent(to: line, editing: line)
        #expect(now.isShownAgain(after: edited(20).height, in: worksheet), "The line sent to is the edited one")
    }

    /// A finger that went down, moved and lifted while the main thread was held up
    /// is told of only by the list going on after it.
    @available(macOS 15, *)
    @Test func theLinesAreScrolledByHandAsAFingerMovesThemAndAsTheyGoOnAfterItAndNotByTheApp() {
        #expect(EditedRow.isByHand(.interacting) && EditedRow.isByHand(.decelerating))
        #expect(!EditedRow.isByHand(.animating), "A scroll the app made")
        #expect(!EditedRow.isByHand(.tracking) && !EditedRow.isByHand(.idle))
    }

    /// The list with the keypad beneath it, without it, and on a screen of
    /// another width.
    private let overKeypad = CGSize(width: 382, height: 235)
    private let alone = CGSize(width: 382, height: 380)
    private let open = CGSize(width: 700, height: 500)

    /// What is said of saving comes above a list whose top is 24 points down the
    /// screen and takes 62 of its points, and goes again. The list's foot is where
    /// it was, as it is not when the system's keyboard takes as much from beneath.
    /// On a Mac there is no list to put, so SwiftUI scrolls to the row.
    @Test func aListWhoseTopAloneMovedShowsTheEditedLineUnlessTheLinesWereScrolledByHand() {
        let (now, worksheet) = (edited(50), Worksheet.started)
        let under = CGSize(width: overKeypad.width, height: overKeypad.height - 62)
        #expect(now.isShown(at: overKeypad, from: 24, in: worksheet))
        #expect(now.isShown(at: under, from: 86, in: worksheet), "The sentence came over the edited line")
        #expect(now.isShown(at: overKeypad, from: 24, in: worksheet))
        now.scrolledByHand()
        #expect(!now.isShown(at: under, from: 86, in: worksheet), "The sentence scrolled the lines as it came")
        #expect(!now.isShown(at: overKeypad, from: 24, in: worksheet), "The sentence scrolled the lines as it went")
        #expect(now.isShown(at: under, from: 24, in: worksheet), "A list shorter at its foot did not show the line")
        #expect(now.isShown(at: overKeypad, from: 24, in: worksheet))
    }

    @Test func theLinesStayWhereTheyAreWhileATitleIsTypedAndAsTheKeypadComesBack() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        let (now, sections) = (edited(50), worksheet.sections.map(\.id))
        #expect(now.isShown(at: overKeypad, in: worksheet) && now.isShown(at: alone, in: worksheet))
        now.title(of: sections[0], isTyped: true)
        #expect(!now.isShown(at: alone, in: worksheet), "The system's keyboard scrolled the title away")
        #expect(!now.isShown(at: open, in: worksheet), "The opened phone scrolled the title away")
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet), "An answer scrolled the title away")
        now.title(of: sections[1], isTyped: true)
        now.title(of: sections[0], isTyped: false)
        #expect(!now.isShown(at: open, in: worksheet), "The title typed before this one ended after it began")
        now.title(of: sections[1], isTyped: false)
        #expect(!now.isTitleTyped(in: worksheet))
        #expect(!now.isShown(at: CGSize(width: 700, height: 300), in: worksheet), "The keypad scrolled the title away")
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet))
    }

    /// Few lines sit at the foot of the list, so without this they would move.
    @Test func theRoomTheKeypadGaveUpIsLeftEmptyBeneathTheLinesWhileATitleIsTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        let (now, section) = (edited(50), worksheet.sections[0].id)
        #expect(now.isShown(at: overKeypad, in: worksheet))
        #expect(now.roomToLeave(in: alone.height, in: worksheet) == 0)
        now.title(of: section, isTyped: true)
        #expect(now.roomToLeave(in: alone.height, in: worksheet) == 145)
        #expect(!now.isShown(at: alone, in: worksheet))
        #expect(now.roomToLeave(in: alone.height, in: worksheet) == 145)
        #expect(now.roomToLeave(in: overKeypad.height, in: worksheet) == 145, "Given up before the title ended")
        #expect(!now.isShown(at: overKeypad, in: worksheet))
        #expect(now.roomToLeave(in: overKeypad.height, in: worksheet) == 145, "Given up as the keypad came back")
        #expect(now.roomToLeave(in: alone.height, in: .started) == 0, "Its divider is gone")
        now.title(of: section, isTyped: false)
        #expect(now.roomToLeave(in: overKeypad.height, in: worksheet) == 0)
        now.title(of: section, isTyped: true)
        #expect(now.roomToLeave(in: overKeypad.height, in: worksheet) == 0, "The list has not been taller for this one")
    }

    /// Each key of a title is a change, so a save can fail while one is typed. The
    /// sentence then takes 62 points from the top of the list.
    @Test func asMuchIsLeftEmptyBeneathTheLinesAsWhatIsSaidOfSavingComesAndGoesWhileATitleIsTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        let (now, section) = (edited(50), worksheet.sections[0].id)
        let under = CGSize(width: alone.width, height: alone.height - 62)
        #expect(now.isShown(at: overKeypad, from: 24, in: worksheet))
        now.title(of: section, isTyped: true)
        #expect(!now.isShown(at: alone, from: 24, in: worksheet))
        #expect(now.roomToLeave(in: alone.height, in: worksheet) == 145)
        #expect(!now.isShown(at: under, from: 86, in: worksheet))
        #expect(now.roomToLeave(in: under.height, in: worksheet) == 145, "The sentence came")
        #expect(!now.isShown(at: alone, from: 24, in: worksheet))
        #expect(now.roomToLeave(in: alone.height, in: worksheet) == 145, "The sentence went")
    }

    @Test func aKeyATapOnALineOrAScreenOfAnotherWidthShowsTheEditedLineOnceATitleIsTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        let section = worksheet.sections[1].id
        let now = edited(50)
        #expect(now.isShown(at: overKeypad, in: worksheet))
        now.title(of: section, isTyped: true)
        // A tap on a line comes before the title's field loses the focus.
        now.isToBeShown()
        #expect(!now.isShown(at: alone, in: worksheet))
        now.title(of: section, isTyped: false)
        #expect(now.isShown(at: overKeypad, in: worksheet) && now.isShownAgain(after: edited(20).height, in: worksheet))
        now.title(of: section, isTyped: true)
        now.title(of: section, isTyped: false)
        #expect(!now.isShown(at: alone, in: worksheet) && now.isShown(at: open, in: worksheet))
    }

    /// The row of a divider that is undone as its title is typed goes without
    /// its field being told that it lost the focus.
    @Test func aTitleWhoseDividerIsGoneIsNoLongerTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        for section in worksheet.sections.map(\.id) {
            let now = edited(50)
            now.title(of: section, isTyped: true)
            #expect(!now.isShown(at: overKeypad, in: worksheet))
            #expect(now.isShown(at: overKeypad, in: .started), "The edited line is not shown again after \(section)")
        }
    }
}
