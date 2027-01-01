import XCTest

/// Which row, key or button has a touch at its edge, and that the rows of a worksheet settle.
extension TouchTests {
    /// The layout of a row must not go by what is measured in it. This worksheet once
    /// had a length that came out again in another last bit each time, was laid out
    /// for ever and never drawn. A step on an app so busy waits minutes, and a picture
    /// of the screen does not wait for the app.
    func testTheRowsSettleAndEachTakesTheTouchesInItAndNoOthers() throws {
        let app = Screen.launched(on: worksheet, opening: [["x*x+y*y<9", "x*x-2"]], plotted: true)
        let drawn = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in MainActor.assumeIsolated { !Self.isBlack(XCUIScreen.main) } }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [drawn], timeout: Screen.patience), .completed, "The app never drew")

        let screen = Screen(app)
        let (above, edited) = (screen.line(holding: "y y"), screen.line("x x minus 2"))
        screen.expectEditedLineAnswered()
        XCTAssertLessThanOrEqual(above.frame.maxY, edited.frame.minY + 0.5, "Two lines have the same touch")
        XCTAssertGreaterThan(edited.frame.height, 34, "The maths does not have the height of its row")

        above.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.95)).tap()
        screen.press("7")
        screen.expect(screen.line(holding: "7 x x plus"), "a tap at the foot of a row is on its line")
        edited.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.05)).tap()
        screen.press("4")
        screen.expect(screen.line("4 x x minus 2"), "a tap at the top of the next row is on that one")
        // The button is over the near side of the answer, and has the touch there.
        screen.expectEditedLineAnswered()
        screen.key(Screen.tools).coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        screen.expect(screen.selected("path line"), "the button's near edge selects the line")
    }

    /// A key takes one that is between it and the next, and a button of the bar, drawn
    /// 36 points tall, one 44 points tall: from 22 above its middle to just short of 22 beneath.
    func testATouchJustPastAKeyOrAButtonOfTheBarIsItsOwn() {
        let screen = Screen(worksheet: worksheet)
        let five = screen.key("5")
        for (across, down) in [(0.5, 0.0), (0.5, 1), (0, 0.5), (1, 0.5)] {
            five.coordinate(withNormalizedOffset: CGVector(dx: across, dy: down))
                .withOffset(CGVector(dx: 4 * across - 2, dy: 4 * down - 2)).tap()
        }
        screen.expect(screen.line("5555"), "a touch 2 points past each side of a key is on it")
        for down in [-21.0, 21] {
            screen.key("Variables").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .withOffset(CGVector(dx: 0, dy: down)).tap()
            let title = screen.app.navigationBars["Variables"].firstMatch
            screen.expect(title, "a touch \(down) points beneath the middle of a button is on it")
            screen.press("Close")
            XCTAssertTrue(title.waitForNonExistence(timeout: Screen.patience), "The panel is open")
        }
    }

    /// Whether the screen has next to nothing on it but black, as before an app first
    /// draws.
    private static func isBlack(_ screen: XCUIScreen) -> Bool {
        guard let image = screen.screenshot().image.cgImage else { return true }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        // The whole of it as one pixel, which is its mean.
        context?.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return pixel[0...2].allSatisfy { $0 < 8 }
    }
}
