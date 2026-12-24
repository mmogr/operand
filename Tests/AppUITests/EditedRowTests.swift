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

    @Test func aRowOfAnotherHeightIsShownAgainUnlessTheLinesWereScrolledByHand() {
        let (now, worksheet) = (edited(50), Worksheet.started)
        #expect(now.isShownAgain(after: edited(20).height, in: worksheet))
        #expect(now.isShownAgain(after: edited(80).height, in: worksheet))
        #expect(!now.isShownAgain(after: nil, in: worksheet), "A line tapped to be edited is not moved")
        now.isScrolledByHand = true
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet))
    }

    @Test func theLinesStayWhereTheyAreWhileATitleIsTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        let (now, sections) = (edited(50), worksheet.sections.map(\.id))
        #expect(now.isShownAtAnotherSize(in: worksheet))
        now.title(of: sections[0], isTyped: true)
        #expect(!now.isShownAtAnotherSize(in: worksheet), "The system's keyboard scrolled the title away")
        #expect(!now.isShownAgain(after: edited(20).height, in: worksheet), "An answer scrolled the title away")
        now.title(of: sections[1], isTyped: true)
        now.title(of: sections[0], isTyped: false)
        #expect(!now.isShownAtAnotherSize(in: worksheet), "The title typed before this one ended after it began")
        now.title(of: sections[1], isTyped: false)
        #expect(now.isShownAtAnotherSize(in: worksheet) && now.isShownAgain(after: edited(20).height, in: worksheet))
    }

    /// The row of a divider that is undone as its title is typed goes without
    /// its field being told that it lost the focus.
    @Test func aTitleWhoseDividerIsGoneIsNoLongerTyped() throws {
        let worksheet = try Worksheet.started.applying(.divideSection(before: line))
        for section in worksheet.sections.map(\.id) {
            let now = edited(50)
            now.title(of: section, isTyped: true)
            #expect(!now.isShownAtAnotherSize(in: worksheet))
            #expect(now.isShownAtAnotherSize(in: .started), "The edited line is not shown again after \(section)")
            #expect(now.isShownAgain(after: edited(20).height, in: .started))
        }
    }
}
