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
        let now = edited(50)
        #expect(now.isShownAgain(after: edited(20).height) && now.isShownAgain(after: edited(80).height))
        #expect(!now.isShownAgain(after: nil), "A line tapped to be edited is not moved")
        now.isScrolledByHand = true
        #expect(!now.isShownAgain(after: edited(20).height))
    }
}
