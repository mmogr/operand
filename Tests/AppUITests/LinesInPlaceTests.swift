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

    /// Ten rows of 50 points that become 36, in a list 260 tall that was scrolled up
    /// 110 points from its end: the row at the top is where it was, and the list
    /// is not at its end again, as it would be 130 points down.
    @Test func theRowsOnScreenStayAsTheRowsAboveGetShorterOrTaller() {
        #expect(LinesInPlace.offset(130, keeping: 20, of: 108, in: 0...100) == 88)
        #expect(LinesInPlace.offset(130, keeping: 20, of: 300, in: 0...740) == 280)
    }

    @Test func theListGoesNoFurtherThanItsEnds() {
        #expect(LinesInPlace.offset(130, keeping: 20, of: 144, in: 0...100) == 100)
        #expect(LinesInPlace.offset(130, keeping: 40, of: 20, in: -8...100) == -8)
        #expect(LinesInPlace.offset(240, keeping: nil, of: nil, in: 0...100) == 100)
        #expect(LinesInPlace.offset(60, keeping: nil, of: nil, in: 0...100) == 60, "No row was to stay")
    }
}
