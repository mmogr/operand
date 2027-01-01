import SwiftUI
import Testing

@testable import AppUI

/// Where an answer goes: beside its line where both fit, and otherwise
/// beneath it; and which edges what is too wide fades at.
@MainActor
struct LineAndAnswerTests {
    @Test func anAnswerIsBesideItsLineOnlyWhereBothFit() {
        func isBeside(_ line: Double, _ answer: Double, wraps: Double? = nil) -> Bool {
            LineAndAnswer.isBeside(line: line, answer: answer, gap: 30, width: 350, wraps: wraps)
        }
        #expect(isBeside(100, 100) && isBeside(100, 220) && !isBeside(100, 221) && !isBeside(400, 10))
        // A sentence is beside the line while it has half the row.
        #expect(isBeside(100, 900, wraps: 130) && isBeside(145, 900, wraps: 130) && !isBeside(146, 900, wraps: 130))
        #expect(isBeside(300, 20, wraps: 130))
        // In larger text it needs more than that, unless it is shorter.
        #expect(!isBeside(20, 900, wraps: 330) && isBeside(20, 300, wraps: 330) && !isBeside(21, 300, wraps: 330))
    }

    /// The height drawn: one row, or two and the space between.
    @Test func theTwoTakeOneRowOrTwo() {
        func height(_ line: Double, _ answer: Double) -> Int? {
            let view = LineAndAnswer(gap: 10, spacing: 5, wraps: nil, end: 0, isEdited: false) {
                Color.red.frame(width: line, height: 20)
                Color.blue.frame(width: answer, height: 30)
            }
            return ImageRenderer(content: view.frame(width: 200)).cgImage?.height
        }
        #expect(height(90, 100) == 30 && height(91, 100) == 55 && height(500, 100) == 55)
    }

    /// The line of one that grows and shrinks beneath it is at the top, whatever is under it.
    @Test func whatIsAlwaysBeneathItsLineIsNotBesideItWhereItFits() {
        func height(_ answer: Double, isBeneath: Bool) -> Int? {
            let view = LineAndAnswer(gap: 10, spacing: 5, wraps: nil, end: 0, isEdited: false) {
                Color.red.frame(width: 20, height: 20)
                Color.blue.frame(width: 20, height: answer).isBeneathLine(isBeneath)
            }
            return ImageRenderer(content: view.frame(width: 200)).cgImage?.height
        }
        #expect(height(30, isBeneath: false) == 30 && height(30, isBeneath: true) == 55)
        #expect(height(90, isBeneath: true) == 115)
    }

    /// The edited line's button has 40 points at the end. A line of 60 and an
    /// answer of 90 fit beside each other with the 10 between and those, whether
    /// or not the line is edited, and one of 61 does not.
    @Test func aRowIsAsTallWhetherOrNotItsLineIsEdited() throws {
        func drawn(_ line: Double, isEdited: Bool) throws -> CGImage {
            let view = LineAndAnswer(gap: 10, spacing: 5, wraps: nil, end: 40, isEdited: isEdited) {
                Color.red.frame(width: line, height: 20)
                Color.blue.frame(width: 90, height: 30)
            }
            return try #require(ImageRenderer(content: view.frame(width: 200)).cgImage)
        }
        for isEdited in [false, true] {
            #expect(try drawn(60, isEdited: isEdited).height == 30 && drawn(61, isEdited: isEdited).height == 55)
        }
        // The answer goes to the row's edge, or leaves the button its room.
        for (isEdited, end) in [(false, 199), (true, 159)] {
            let image = try drawn(60, isEdited: isEdited)
            #expect(try ScreenLayoutTests.pane(in: image, across: end, down: 15) == "graph")
            #expect(try ScreenLayoutTests.pane(in: image, across: end - 90, down: 15) != "graph")
        }
    }

    /// However wide and tall what goes over the line is.
    @Test func whatIsOverTheLineTakesNoRoom() {
        func height(_ over: CGSize) -> Int? {
            let view = LineAndAnswer(gap: 10, spacing: 5, wraps: nil, end: 0, isEdited: false) {
                Color.red.frame(width: 90, height: 20)
                Color.blue.frame(width: 100, height: 30)
                Color.green.frame(width: over.width, height: over.height).isOverLine()
            }
            return ImageRenderer(content: view.frame(width: 200)).cgImage?.height
        }
        #expect(height(CGSize(width: 10, height: 20)) == 30 && height(CGSize(width: 190, height: 60)) == 30)
    }

    /// Beside something else, as in the Variables panel, where it would
    /// otherwise take the touches of the row.
    @Test func whatScrollsSidewaysIsNoWiderThanItNeedsToBe() {
        func width(_ content: Double, in room: Double) -> Int? {
            let view = SidewaysScroll { _ in Color.red.frame(width: content, height: 20) }.background(.blue)
            var size = 0.0
            let measured = view.onGeometryChange(for: Double.self) {
                $0.size.width
            } action: {
                size = $0
            }
            _ =
                ImageRenderer(
                    content: HStack {
                        measured
                        Spacer(minLength: 0)
                    }.frame(width: room)
                ).cgImage
            return Int(size)
        }
        #expect(width(60, in: 200) == 60 && width(500, in: 200) == 200)
    }

    @Test func whatIsTooWideFadesAtEachEdgeItRunsPast() {
        typealias Hidden = SidewaysScroll<EmptyView>.Hidden
        func hidden(from offset: Double, of width: Double) -> Hidden {
            Hidden(ScrolledExtent(offset: offset, width: width, shown: 100))
        }
        #expect(!hidden(from: 0, of: 100).isAny)
        #expect(hidden(from: 0, of: 300) == Hidden(leading: false, trailing: true))
        #expect(hidden(from: 80, of: 300) == Hidden(leading: true, trailing: true))
        #expect(hidden(from: 200, of: 300) == Hidden(leading: true, trailing: false))
    }

    /// In a line 300 points wide, 100 of them in sight, with 20 to be clear
    /// at each side of the caret.
    @Test func aCaretInSightScrollsNothingAndOneOutOfSightAsLittleAsShowsIt() {
        func scrolled(from offset: Double, caret: Double) -> Double? {
            ScrolledExtent(offset: offset, width: 300, shown: 100).offset(showing: caret, by: 20)
        }
        for caret in [100.0, 130, 160] { #expect(scrolled(from: 80, caret: caret) == nil) }
        #expect(scrolled(from: 80, caret: 99) == 79 && scrolled(from: 80, caret: 161) == 81)
        #expect(scrolled(from: 80, caret: 0) == 0 && scrolled(from: 80, caret: 300) == 200)
        // At an end of the line there is nothing past the caret to show.
        #expect(scrolled(from: 0, caret: 0) == nil && scrolled(from: 200, caret: 300) == nil)
    }
}
