import XCTest

/// The app as a reader touches it, on a worksheet that starts empty or with the
/// lines a test gives it. What is on screen is found by what VoiceOver reads.
@MainActor struct Screen {
    let app: XCUIApplication

    /// The app as it is installed. `XCUIApplication()` is what the test run names
    /// as the app under test, which `scripts/test_engine.sh` does not have be
    /// this one, as xcodebuild would then install it inside the first test.
    static var operand: XCUIApplication { XCUIApplication(bundleIdentifier: "com.mattogrady.operand") }
    /// How long a change is waited for, in seconds. Only a test that is to
    /// fail waits as long.
    static let patience = 20.0
    /// The menu at the end of the toolbar, as the system calls it.
    static let menu = "More"
    /// The button at the end of the edited line.
    static let tools = "Tools for this line"
    /// What the app is told of a test that `opensMenus`.
    private static let stillMenus = "OPERAND_STILL_MENUS"

    /// Starts the app with a folder of its own for its worksheet, so it
    /// neither opens nor changes the one saved in the simulator. It opens on
    /// `lines`, if there are any, those of each section in turn, each with its curve
    /// if `plotted` and otherwise each of `plotting`, with its text at
    /// the size the simulator has or at the largest there is. With `heldUp` the app
    /// is held up for that many seconds from each touch of its lines, as a busy one
    /// is, and is told only then of what the finger did meanwhile. If it `turns`, it
    /// asks the system to turn it on its side. Its keypad has the key of the brace, which
    /// it has not otherwise, if it `hasBrace`. A test that `opensMenus` of the bar has
    /// the system draw them with no animation: the first that a slow app opens can go
    /// on being animated until it is closed, and XCTest waits a minute for that before
    /// and after a touch. On GitHub's machine 19 of 20 did, and left it so slow that the
    /// app often could not be ended.
    init(
        worksheet: URL, opening lines: [String]..., plotted: Bool = false, textIsLargest: Bool = false,
        heldUp: Double? = nil, turns: Bool = false, plotting: Set<String> = [], hasBrace: Bool = false,
        opensMenus: Bool = false
    ) {
        let app = Self.launched(
            on: worksheet, opening: lines, plotted: plotted, textIsLargest: textIsLargest, heldUp: heldUp,
            turns: turns, plotting: plotting, hasBrace: hasBrace, opensMenus: opensMenus)
        self.init(app)
    }

    /// The `app` once it is started and shows its keypad.
    init(_ app: XCUIApplication) {
        self.app = app
        expect(key("execute"), "the app shows its keypad")
    }

    /// The app as it is started, which may show nothing yet.
    static func launched(
        on worksheet: URL, opening lines: [[String]], plotted: Bool = false, textIsLargest: Bool = false,
        heldUp: Double? = nil, turns: Bool = false, plotting: Set<String> = [], hasBrace: Bool = false,
        opensMenus: Bool = false
    ) -> XCUIApplication {
        if !lines.isEmpty {
            do {
                try SavedLines(lines, plotted: plotted, plotting: plotting).save(in: worksheet)
            } catch {
                XCTFail("The lines to open were not saved: \(error)")
            }
        }
        let app = operand
        if textIsLargest {
            app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launchEnvironment["OPERAND_WORKSHEET_FOLDER"] = worksheet.path(percentEncoded: false)
        if let heldUp { app.launchEnvironment["OPERAND_HELD_UP"] = "\(heldUp)" }
        if turns { app.launchEnvironment["OPERAND_TURNED"] = "1" }
        if hasBrace { app.launchEnvironment["OPERAND_BRACE_KEY"] = "1" }
        if opensMenus { app.launchEnvironment[stillMenus] = "1" }
        app.launch()
        return app
    }

    /// The text on screen that begins with `start`.
    func text(beginning start: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }

    /// A key, a tool of the edited line or another button.
    func key(_ name: String) -> XCUIElement { app.buttons[name].firstMatch }

    /// The level of a selection or the tab `name`, while it is the selected one.
    func selected(_ name: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "(identifier == %@ OR label == %@) AND selected == true", name, name)
        ).firstMatch
    }

    /// The words `words`, as an alert or a title has them.
    func text(_ words: String) -> XCUIElement { app.staticTexts[words].firstMatch }

    func press(_ keys: String...) {
        for name in keys {
            if name == Self.menu { expectStillMenus() }
            key(name).tap()
        }
    }

    /// Holds Undo until its menu opens.
    func openUndosMenu(_ name: String = "Undo") {
        expectStillMenus()
        key(name).press(forDuration: 1)
    }

    /// Fails a test that opens a menu of the bar and did not say that it `opensMenus`.
    private func expectStillMenus() {
        XCTAssertNotNil(app.launchEnvironment[Self.stillMenus], "It opens a menu, so it says that it opensMenus")
    }

    /// The expression that reads `value`.
    func line(_ value: String) -> XCUIElement { element("label == 'Expression' AND value == %@", value) }

    /// The answer that reads `value`.
    func answer(_ value: String) -> XCUIElement { element("label == 'Result' AND value == %@", value) }

    /// The expression that has `part` in what it reads.
    func line(holding part: String) -> XCUIElement { element("label == 'Expression' AND value CONTAINS %@", part) }

    /// The expression whose value begins with `start`.
    func line(beginning start: String) -> XCUIElement {
        element("label == 'Expression' AND value BEGINSWITH %@", start)
    }

    /// Where the row of the line that reads `value` is drawn, if the line has a result.
    func row(of value: String) -> CGRect? { rows()?.frame(of: value) }

    /// The rows of the lines that have a result, all from one reading of the app.
    func rows() -> Rows? { (try? app.snapshot()).map(Rows.init) }

    /// The one answer on screen.
    var answer: XCUIElement { element("label == %@", "Result") }

    /// The answer whose value begins with `start`.
    func answer(beginning start: String) -> XCUIElement {
        element("label == 'Result' AND value BEGINSWITH %@", start)
    }

    var graphButton: XCUIElement { app.switches["Graph"].firstMatch }

    /// Whether the system has the bar across the top, as on a phone that does not
    /// fold, and not down one side, as on a closed iPhone Duo: there Graph is over
    /// the menu at the bar's end, or in it, and across the top the two are side by
    /// side.
    var barIsAcrossTheTop: Bool {
        graphButton.waitForExistence(timeout: 5) && graphButton.frame.maxY > key(Self.menu).frame.minY
    }

    /// The graph, while it says it draws `curves`, such as "1 curve".
    func graph(_ curves: String) -> XCUIElement { element("label == 'Graph' AND value CONTAINS %@", curves) }

    /// The slider of `name`, while it reads `value`, or whatever it reads.
    func slider(_ name: String, at value: String? = nil) -> XCUIElement {
        guard let value else { return element("value != '' AND label == %@", name) }
        return element("label == '\(name)' AND value == %@", value)
    }

    /// The curve of the line that reads `value`, in the legend.
    func legend(_ value: String) -> XCUIElement { element("label BEGINSWITH 'Legend, ' AND value == %@", value) }

    /// The graph, whether or not it draws a curve.
    var graph: XCUIElement { graph("x from") }

    /// Waits until `count` lines have an answer, so the engine has loaded and
    /// nothing the lines asked it for is still running.
    func expectAnswers(_ count: Int, file: StaticString = #filePath, line: UInt = #line) {
        let answers = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == 'Result' OR label BEGINSWITH 'Worked out'"))
        let all = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == %d", count), object: answers)
        let came = XCTContext.runActivity(named: "the engine answers \(count) lines") { _ in
            XCTWaiter.wait(for: [all], timeout: Self.patience)
        }
        XCTAssertEqual(came, .completed, "The engine did not answer \(count) lines", file: file, line: line)
    }

    /// The dot of a marked point, by what it reads, as "Root, x 1".
    func dot(_ name: String) -> XCUIElement { element("label == %@", name) }

    /// The label of the place selected, by its title, as "Root".
    func pointLabel(_ title: String) -> XCUIElement { element("label == %@", title) }

    /// What is said of the point traced along the one curve, or nothing when
    /// it is not traced.
    var traced: String {
        element("label BEGINSWITH %@", "Trace curve").value as? String ?? ""
    }

    private func element(_ format: String, _ value: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: format, value)).firstMatch
    }

    /// Taps the system keyboard's return key.
    func endTyping() {
        app.keyboards.buttons.matching(NSPredicate(format: "label ==[c] 'return'")).firstMatch.tap()
    }

    /// Waits until the edited line has its answer. One taller than its line, as a
    /// fraction is, moves the button at the line's end and the tools beside it, and a
    /// touch aimed at them before that can miss.
    func expectEditedLineAnswered(file: StaticString = #filePath, line: UInt = #line) {
        let row = app.otherElements.matching(NSPredicate(format: "selected == true"))
            .containing(NSPredicate(format: "label == 'Result' OR label BEGINSWITH 'Worked out'"))
        expect(row.firstMatch, "the edited line is answered", file: file, line: line)
    }

    /// Selects the whole of the edited line with the button at its end, once the
    /// line is answered. One that is not `answered`, as an equation, waits for
    /// nothing.
    func selectLine(answered: Bool = true) {
        if answered { expectEditedLineAnswered() }
        press(Self.tools)
        expect(key("badge Plot"), "Plot is offered on the line selected")
    }

    /// Waits until `element` is on screen, or fails saying `step` did not
    /// happen.
    func expect(_ element: XCUIElement, _ step: String, file: StaticString = #filePath, line: UInt = #line) {
        let came = XCTContext.runActivity(named: step) { _ in
            // The wait looks for the first time only after a second.
            element.exists || element.waitForExistence(timeout: Self.patience)
        }
        XCTAssert(came, "It did not happen that \(step)", file: file, line: line)
    }

    /// Waits until `field` reads `words`, which have been typed in it, or fails with
    /// what it reads last. XCTest types a word's letters together, and a slow app
    /// shows them one after another once it is done typing.
    func expectTyped(_ words: String, in field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let isRead = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", words), object: field)
        XCTContext.runActivity(named: "\(words) is read in the field it is typed in") { _ in
            // The wait looks for the first time only after a second.
            if field.value as? String != words { _ = XCTWaiter.wait(for: [isRead], timeout: Self.patience) }
        }
        XCTAssertEqual(field.value as? String, words, file: file, line: line)
    }

    /// Waits until `element`, which is on screen, takes a touch, or fails with
    /// `fault`. On a slow machine the system has said once that a tool took none
    /// just after its bubble came, and why is not known. So one that is waited for
    /// and comes is told of in a line that scripts/touch_watch.py passes on to the
    /// log, with where the element was at the first answer and is at the last.
    func expectTouch(on element: XCUIElement, _ fault: String, file: StaticString = #filePath, line: UInt = #line) {
        if element.isHittable { return }
        func place() -> String { element.exists ? "\(element.frame)" : "nowhere" }
        let (began, first) = (Date.now, place())
        let takes = element.wait(for: \.isHittable, toEqual: true, timeout: Self.patience)
        let seconds = String(format: "%.1f", Date.now.timeIntervalSince(began))
        XCTAssertTrue(takes, fault, file: file, line: line)
        let places = "at \(first), then \(place()), in a window at \(app.windows.firstMatch.frame)"
        print("A touch was waited for: \(fault), for \(seconds) s, \(places)")
    }
}

extension XCUIElement {
    /// The place `fraction` of the way across the element, from 0 to 1, halfway
    /// down it.
    @MainActor func place(across fraction: Double) -> XCUICoordinate {
        coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5))
    }
}

extension XCUICoordinate {
    /// A finger put down here, moved to `end` at once at `speed` points a
    /// second, and lifted. The faster it is, the further from `end` the
    /// last movement the app is told of.
    @MainActor func drag(to end: XCUICoordinate, speed: Double) {
        press(forDuration: 0, thenDragTo: end, withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: 0)
    }
}
