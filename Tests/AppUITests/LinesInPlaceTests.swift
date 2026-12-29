import Testing

@testable import AppUI
@testable import Worksheet

/// Where a list the reader scrolled is put as an answer makes its rows another
/// height.
@MainActor
struct LinesInPlaceTests {
    private func row(_ line: Int) -> RowID { RowID(section: SectionID(0), line: LineID(line)) }

    @Test func theFirstRowThatBeginsOnScreenIsTheOneThatStays() {
        let places = LinesInPlace()
        for line in 0..<5 { places.place(row(line), at: Double(line) * 50) }
        #expect(places.topRow(from: 0) == row(0))
        #expect(places.topRow(from: 100) == row(2))
        #expect(places.topRow(from: 101) == row(3))
        places.place(row(3), at: nil)
        #expect(places.topRow(from: 101) == row(4), "A row no longer drawn was taken")
        #expect(places.topRow(from: 201) == nil)
    }

    /// Eleven rows as tall as in a simulator, the sixth a sixth of a point beneath
    /// the top of a list that stops at thirds of a point. Each answer makes a row
    /// above it taller, by what one did there, and the list is left a little off:
    /// were the row looked for again at each, the last answer would find the seventh.
    @Test func theSameRowStaysAtTheSamePlaceForEveryAnswer() throws {
        let places = LinesInPlace()
        for line in 0...10 { places.place(row(line), at: 362.1628 + Double(line - 5) * 37.7543) }
        var offset = 362.0
        for growth in [33.2613, 33.3158, 33.2613, 33.3159, 32.8521, 33.2067, 33.2613] {
            let stays = try #require(places.rowToStay(from: offset, pixel: 1 / 3))
            #expect(stays.row == row(5), "Another row was kept, \(offset) points down")
            for line in 1...10 { places.place(row(line), at: try #require(places.tops[row(line)]) + growth) }
            let top = try #require(places.tops[stays.row])
            offset = (LinesInPlace.offset(offset, keeping: stays.place, of: top, in: 0...2000) * 3).rounded() / 3
            places.leave(stays, at: offset)
            #expect(abs(top - offset - 0.1628) < 0.17, "The row was left \(top - offset) points beneath the top")
        }
    }

    @Test func anotherRowStaysOnceTheOneThatDidIsMovedOrGone() {
        let places = LinesInPlace()
        for line in 0..<5 { places.place(row(line), at: Double(line) * 50) }
        places.leave(LinesInPlace.Kept(row: row(2), place: 10, left: 10), at: 90)
        #expect(places.rowToStay(from: 90, pixel: 1 / 3)?.row == row(2))
        #expect(places.rowToStay(from: 40, pixel: 1 / 3)?.row == row(1), "The list was scrolled")
        places.place(row(2), at: 180)
        #expect(places.rowToStay(from: 90, pixel: 1 / 3)?.row == row(3), "The rows above changed otherwise")
        places.place(row(2), at: nil)
        #expect(places.rowToStay(from: 90, pixel: 1 / 3)?.row == row(3), "The row is no longer drawn")
    }

    /// Three sections of three lines each, with the rows named drawn.
    @Test func theListIsMadeAgainOnceNoRowIsLeftFromTheFirstDrawnOn() throws {
        let line = ["7", "execute"]
        let session = try WorksheetSessionTests.pressing(
            line + line + line + ["section divider"] + line + line + line + ["section divider"] + line + line + ["7"])
        let was = RowID.shown(of: session.history.present, session.folding)
        #expect(was.count == 9)
        func isMadeAgain(drawing drawn: Range<Int>, after change: () -> Void) -> Bool {
            let places = LinesInPlace()
            for row in drawn { places.place(was[row], at: Double(row) * 50) }
            change()
            return places.losesAllDrawn(of: was, leaving: RowID.shown(of: session.history.present, session.folding))
        }
        let sections = session.history.present.sections.map(\.id)
        #expect(!isMadeAgain(drawing: 6..<9) {}, "Nothing changed")
        #expect(isMadeAgain(drawing: 6..<9) { session.toggle(sections[2]) }, "The rows left are all above")
        session.toggle(sections[2])
        #expect(!isMadeAgain(drawing: 5..<9) { session.toggle(sections[2]) }, "A row drawn is left")
        session.toggle(sections[2])
        #expect(!isMadeAgain(drawing: 3..<6) { session.toggle(sections[1]) }, "Rows beneath take their place")
        session.toggle(sections[1])
        #expect(!isMadeAgain(drawing: 0..<0) { session.clear() }, "No row was drawn")
        session.undo()
        #expect(isMadeAgain(drawing: 0..<3) { session.clear() }, "The one row there is new")
        let one = RowID.shown(of: session.history.present, session.folding)
        #expect(one.count == 1)
        let places = LinesInPlace()
        places.place(one[0], at: 16)
        #expect(!places.losesAllDrawn(of: one, leaving: was), "An undo of a clear gives back more rows")
    }

    /// It is drawn at the nearest pixel, which is where the list begins.
    @Test func aRowUnderHalfAPixelAboveTheTopIsDrawnWhole() {
        let places = LinesInPlace()
        for line in 0..<3 { places.place(row(line), at: Double(line) * 50) }
        #expect(places.rowToStay(from: 50.16, pixel: 1 / 3)?.row == row(1))
        #expect(places.rowToStay(from: 50.17, pixel: 1 / 3)?.row == row(2))
    }

    /// Ten rows of 50 points that become 36, in a list 260 tall that was scrolled up
    /// 110 points from its end: the row at the top is where it was, and the list
    /// is not at its end again, as it would be 130 points down.
    @Test func theRowsOnScreenStayAsTheRowsAboveGetShorterOrTaller() {
        #expect(LinesInPlace.offset(130, keeping: 20, of: 108, in: 0...100) == 88)
        #expect(LinesInPlace.offset(130, keeping: 20, of: 300, in: 0...740) == 280)
    }

    /// A drag of 110 points that was over before the app was told of it, of which the
    /// system moves the lines by none; one it is told of where the finger has moved
    /// 40 points, which the system takes up at once, 10 points from where the finger
    /// went down; and one it is told of in time, which the system puts off for a
    /// frame. A finger within 10 points of where it went down drags nothing.
    @Test func aDragMovesTheLinesAsFarAsTheFingerMovedBeforeTheAppWasToldOfIt() {
        #expect(LinesInPlace.madeUp(of: 110, less: 0) == 100)
        #expect(LinesInPlace.madeUp(of: -110, less: 0) == -100)
        #expect(LinesInPlace.madeUp(of: 40, less: 30) == 0)
        #expect(LinesInPlace.madeUp(of: -40, less: -30) == 0)
        #expect(LinesInPlace.madeUp(of: 14, less: 0) == 4)
        #expect(LinesInPlace.madeUp(of: 8, less: 0) == 0 && LinesInPlace.madeUp(of: -10, less: 0) == 0)
        #expect(LinesInPlace.madeUp(of: 30, less: 25) == 0, "The lines were moved back against the finger")
    }

    @Test func theListGoesNoFurtherThanItsEnds() {
        #expect(LinesInPlace.offset(130, keeping: 20, of: 144, in: 0...100) == 100)
        #expect(LinesInPlace.offset(130, keeping: 40, of: 20, in: -8...100) == -8)
        #expect(LinesInPlace.offset(240, keeping: nil, of: nil, in: 0...100) == 100)
        #expect(LinesInPlace.offset(60, keeping: nil, of: nil, in: 0...100) == 60, "No row was to stay")
    }
}
