import XCTest

/// What a touch does in the app itself, on a simulator. No test of the
/// package sees it: which gesture has a touch, and which row is drawn again,
/// are settled by SwiftUI and UIKit in the running app. It holds no test, as
/// each class made from it would run it.
@MainActor class TouchTestCase: XCTestCase {
    /// The folder the app keeps the test's worksheet in, new for each test.
    private(set) var worksheet = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)

    override func setUp() async throws { continueAfterFailure = false }

    /// A test that failed keeps what was on screen in the result bundle. A
    /// failure in here does not stop it: XCTest never goes on to the next test
    /// after one that does, so the run would stall.
    override func tearDown() async throws {
        continueAfterFailure = true
        if let testRun, testRun.totalFailureCount > 0 {
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "failed \(name)"
            screen.lifetime = .keepAlways
            add(screen)
        }
        Screen.operand.terminate()
        try? FileManager.default.removeItem(at: worksheet)
    }

    /// Holds `line` until it lifts, and drops it on `target`. The gesture is
    /// timed before it starts, so nothing in it can be waited for. The app
    /// lifts a line about 0.6 s after the touch, and the drop is lost when the
    /// finger lifts before the app has answered that the line is over
    /// `target`. Both come late when the app's main thread is held up. With it
    /// held for 400 or 600 ms at a time, 4 drops of 5 came through with these
    /// times, and none of 8 with 1 s and 0.5 s, though `druid` was running.
    func lift(_ line: XCUIElement, to target: XCUIElement) {
        line.press(forDuration: 3, thenDragTo: target, withVelocity: .default, thenHoldForDuration: 3)
    }
}
