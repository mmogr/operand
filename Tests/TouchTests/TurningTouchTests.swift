import XCTest

/// Which phones turn the app as they are turned: an iPhone Duo does, and one that
/// does not fold keeps it upright. Each test is of one of the two, and is skipped
/// on the other.
@MainActor final class TurningTouchTests: TouchTestCase {
    override func tearDown() async throws {
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .portrait
        try await super.tearDown()
    }

    /// Turned to either side, and started while it is on it, the app is as it was
    /// upright, with its keys as high and its bars where they were. As nothing is to
    /// change, there is nothing to wait for, so each turn is given two seconds. A
    /// phone that does turn the app has done so in under one.
    func testAPhoneThatDoesNotFoldKeepsTheAppUpright() throws {
        var screen = Screen(worksheet: worksheet)
        try XCTSkipUnless(screen.barIsAcrossTheTop, "This iPhone folds, and turns the app")
        let upright = places(in: screen)
        XCTAssertGreaterThan(upright.window.height, upright.window.width, "The app was on its side to begin with")
        for (side, name) in [(UIDeviceOrientation.landscapeLeft, "left"), (.landscapeRight, "right")] {
            XCUIDevice.shared.orientation = side
            Thread.sleep(forTimeInterval: 2)
            XCTAssertEqual(places(in: screen), upright, "The app was turned with the phone to the \(name)")
            screen.app.terminate()
            screen = Screen(worksheet: worksheet)
            XCTAssertEqual(places(in: screen), upright, "The app started on its side, on a phone turned to the \(name)")
        }
    }

    /// A closed iPhone Duo turns the app: the window is as wide as it was high, and
    /// the bar, which has room for its menu alone there, and the tabs are down one
    /// side of it still. The simulator does not tell the app that an iPhone Duo is
    /// turned, so the app asks the system to turn it (`turns`), which the system does
    /// only where the app may be so.
    func testAClosedIPhoneDuoTurnsTheApp() throws {
        var screen = Screen(worksheet: worksheet)
        try XCTSkipIf(screen.barIsAcrossTheTop, "This iPhone does not fold, and keeps the app upright")
        let upright = places(in: screen)
        screen.app.terminate()
        screen = Screen(worksheet: worksheet, turns: true)
        // While it turns, everything is somewhere between.
        let onItsSide = CGSize(width: upright.window.height, height: upright.window.width)
        XCTAssertTrue(
            screen.app.windows.firstMatch.wait(for: \.frame.size, toEqual: onItsSide, timeout: Screen.patience),
            "The app was not turned")
        XCTAssertFalse(screen.graphButton.exists, "Graph is in the bar still")
        let turned = places(in: screen)
        let strip = upright.window.width - upright.tab.minX + 20
        let isAtTheLeft = max(turned.menu.maxX, turned.tab.maxX) < strip
        let isAtTheRight = min(turned.menu.minX, turned.tab.minX) > turned.window.width - strip
        XCTAssertTrue(isAtTheLeft || isAtTheRight, "The bars are not down one side: \(turned)")
        XCTAssertLessThan(turned.seven.height, upright.seven.height, "The keypad is as it was upright")
    }

    private struct Places: Equatable {
        let window, seven, menu, tab: CGRect
    }

    /// Where the window, a digit key, the bar's menu and the first tab are.
    private func places(in screen: Screen) -> Places {
        Places(
            window: screen.app.windows.firstMatch.frame, seven: screen.key("7").frame,
            menu: screen.key(Screen.menu).frame, tab: screen.app.buttons["Basic"].firstMatch.frame)
    }
}
