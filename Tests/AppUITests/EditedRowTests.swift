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
