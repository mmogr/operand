import XCTest

/// What the lines that start as `f(x) =` say of their sign, where an answer
/// would be, as VoiceOver finds it on screen.
@MainActor final class DefinitionTouchTests: TouchTestCase {
    private static let definition = "f of x is defined as x squared"
    private static let equation = "f open bracket x close bracket equals 4"
    private static let long = "f open bracket x close bracket equals 1 plus 2 plus x plus x plus x plus x plus x"

    /// The words of `line` are clear of its maths, beside it or beneath it.
    private func expect(_ words: XCUIElement, clearOf line: XCUIElement, on screen: Screen) {
        screen.expect(words, "the words are on screen")
        // The maths takes a touch 9 points beneath itself, and the words take none.
        let (frame, maths) = (words.frame, line.frame)
        XCTAssertTrue(
            frame.minX >= maths.maxX || frame.minY >= maths.maxY - 9, "\(frame) is over the maths at \(maths)")
        XCTAssertTrue(screen.app.windows.firstMatch.frame.contains(frame), "\(frame) is off the screen")
    }

    /// At each size the definition's words, and the equations', are clear of the
    /// maths, and a line touched to be edited is as tall as it was, with its words
    /// where they were. The lines can scroll for it.
    func testWhatTheSignMeansIsBesideTheLineOrBeneathItAtEachTextSize() {
        for textIsLargest in [false, true] {
            let screen = Screen(
                worksheet: worksheet, opening: ["f(x):x^2", "f(x)=4"], textIsLargest: textIsLargest)
            let (first, second) = (screen.line(Self.definition), screen.line(Self.equation))
            expect(screen.text("defines f"), clearOf: first, on: screen)
            expect(screen.text("equation"), clearOf: second, on: screen)
            func places() -> [Double] {
                let (words, top) = (screen.text("defines f").frame, first.frame.minY)
                return [first.frame.height, words.minY - top, words.height, second.frame.minY - top]
            }
            let before = places()
            first.tap()
            screen.expect(screen.key(Screen.tools), "the line touched is edited")
            for (now, was) in zip(places(), before) {
                XCTAssertEqual(now, was, accuracy: 0.5, "The line is not as tall as it is edited")
            }
        }
    }

    /// `f(x) = x²` by the key, and then `f(3)`; and what a press held on the key
    /// offers, straight above it at its left and its right.
    func testTheKeyTypesTheFunctionItShowsAndOffersTwoMoreWhileItIsHeld() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Calculus", "f of x", "equals", "x", "Basic", "power", "2", "execute")
        screen.press("Letters", "f", "Basic", "brackets", "3")
        screen.expect(screen.answer("9"), "f(3) is 9")
        screen.press("execute", "Calculus")
        let key = screen.key("f of x")
        for (across, name) in [(-0.5, "g"), (0.5, "h")] {
            let start = key.place(across: 0.5)
            let end = start.withOffset(CGVector(dx: across * key.frame.width, dy: -1.1 * key.frame.height))
            start.press(forDuration: 1, thenDragTo: end, withVelocity: 200, thenHoldForDuration: 0.2)
            screen.press("equals", "x")
            screen.expect(screen.line("\(name) of x is defined as x"), "a press held on f(x) offers \(name)(x)")
            screen.press("execute")
        }
    }

    /// Typed key by key: the first says that it defines f, and the next, too long
    /// for the word beside it, has it beneath and can be solved.
    func testADefinitionAndAnEquationTypedSayWhichTheyAre() {
        let screen = Screen(worksheet: worksheet)
        screen.press("Calculus", "f of x", "equals", "x", "Basic", "power", "2")
        screen.expect(screen.line(Self.definition), "the key types f(x)")
        screen.expect(screen.text("defines f"), "the line says that it defines f")
        screen.press("execute", "Letters", "f", "Basic", "brackets", "x", "close brackets", "equals", "1", "plus", "2")
        for _ in 0..<5 { screen.press("plus", "x") }
        expect(screen.text("equation"), clearOf: screen.line(Self.long), on: screen)
        screen.press(Screen.tools)
        screen.expect(screen.key("badge Solve for x"), "the equation can be solved")
        XCTAssertTrue(screen.text("equation").exists, "The word went as the tools came")
    }
}
