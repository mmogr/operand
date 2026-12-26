import XCTest

/// The worksheets README.md shows, typed and worked out in the app. Each test ends
/// by keeping a picture named `readme`, which `make readme-pictures` puts in
/// docs/pictures. Nothing else runs them.
@MainActor final class ReadmePictureTests: TouchTestCase {
    /// Keeps what is on screen, once what was touched last has come to rest.
    private func picture(_ name: String) {
        Thread.sleep(forTimeInterval: 1.5)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "readme \(name)"
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testAnEquationIsSolvedAndAnIntegralWorkedOut() {
        let screen = Screen(worksheet: worksheet)
        screen.press("x", "power", "2", "next slot", "equals", "4")
        screen.press(Screen.tools, "badge Solve for x")
        screen.expect(screen.answer(beginning: "x equals negative 2"), "the equation is solved")
        screen.press("execute", "execute", "Calculus", "definite integral", "0", "next slot", "Basic", "pi")
        screen.press("next slot", "Trigonometry", "sine", "x", "next slot", "next slot", "x")
        screen.expect(screen.answer("2"), "the integral is worked out")
        picture("worksheet")
    }

    func testASelectionShowsWhatCanBeDoneWithIt() {
        let screen = Screen(worksheet: worksheet)
        screen.press("x", "power", "2", "next slot", "plus", "3", "x")
        screen.expectEditedLineAnswered()
        screen.press(Screen.tools)
        screen.expect(screen.key("badge Factor"), "a sum can be factored")
        picture("tools")
    }

    func testACurveHasItsRootsMarkedAndASlider() {
        let screen = Screen(worksheet: worksheet)
        screen.press("x", "power", "2", "next slot", "minus", "Letters", "a")
        screen.selectLine()
        screen.press("badge Plot")
        screen.expect(screen.dot("Root, x 1"), "the curve's root is marked")
        screen.expect(screen.slider("a", at: "1"), "a has its slider")
        picture("graph")
    }
}
