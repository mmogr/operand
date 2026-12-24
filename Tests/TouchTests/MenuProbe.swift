import XCTest

/// Opens a system menu, uses it and ends the app, in several states of the app (#366).
@MainActor final class MenuProbe: TouchTestCase {
    private func clock(_ what: String, _ step: () -> Void) {
        let start = Date()
        step()
        print("PROBE \(name) \(what) \(String(format: "%.1f", Date().timeIntervalSince(start))) s")
    }

    private func menu(_ mode: String) {
        continueAfterFailure = true
        let app = Screen.operand
        if !mode.contains("bare") {
            do { try SavedLines([["7", "8-x", "9-x"]]).save(in: worksheet) } catch { XCTFail("\(error)") }
        } else {
            try? FileManager.default.createDirectory(at: worksheet, withIntermediateDirectories: true)
        }
        app.launchEnvironment["OPERAND_WORKSHEET_FOLDER"] = worksheet.path(percentEncoded: false)
        app.launchEnvironment["OPERAND_PROBE"] = mode
        app.launch()
        let button = app.buttons["Worksheet menu"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        if mode.contains("undo") {
            let keys = mode.contains("one") ? ["7"] : mode.contains("bar") ? ["Undo"] : ["7", "Undo"]
            for key in keys { app.buttons[key].firstMatch.tap() }
            if mode.contains("settled") { Thread.sleep(forTimeInterval: 15) }
            clock("\(mode) opened") { app.buttons["Undo"].firstMatch.press(forDuration: 1) }
            clock("\(mode) item") {
                let redo = app.buttons["Redo"].firstMatch
                // With nothing undone Redo is dimmed, and a touch beside the menu puts it away.
                if redo.isEnabled { redo.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.05)).tap() }
            }
            XCTAssertTrue(app.buttons["Redo"].firstMatch.waitForNonExistence(timeout: 20), "The menu is up")
        } else {
            if mode.contains("keys") { for key in ["7", "Undo"] { app.buttons[key].firstMatch.tap() } }
            clock("\(mode) opened") { button.tap() }
            if mode.contains("hold") { Thread.sleep(forTimeInterval: 4) }
            clock("\(mode) item") { app.buttons["Help"].firstMatch.tap() }
        }
        if mode.contains("rested") { Thread.sleep(forTimeInterval: 15) }
        if mode.contains("then") {
            clock("\(mode) key") { app.buttons["9"].firstMatch.tap() }
            let lines = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Expression'"))
            print("PROBE \(name) lines \(lines.allElementsBoundByIndex.map { $0.value as? String ?? "" })")
        }
        if let said = try? String(contentsOf: worksheet.appending(path: "animations.txt"), encoding: .utf8) { print(said) }
        clock("\(mode) ended") { app.terminate() }
        print("PROBE \(name) state \(app.state.rawValue)")
    }

    // Undo's menu, each a test of its own, so an app that does not end stops no other.
    func testA() { menu("undo dump early") }
    func testB() { menu("undo dump one rested") }
    func testC() { menu("undo dump one plain early") }
    func testD() { menu("undo dump free bar rested") }
    func testE() { menu("undo dump one early") }
    func testF() { menu("undo dump then") }
    func testG() { menu("undo dump one plain rested") }
    func testH() { menu("undo dump then") }
}

/// A title typed far from the edited line, again and again, with what became of its field.
@MainActor final class TitleProbe: TouchTestCase {
    func testTitle() {
        continueAfterFailure = true
        for turn in 1...ProbeOrder.titles {
            let trace = worksheet.appending(path: "title.txt")
            try? FileManager.default.removeItem(at: worksheet)
            let lines = (11...24).map(String.init)
            Screen.extra = ["TRACE": trace.path(percentEncoded: false)]
            let screen = Screen(worksheet: worksheet, opening: lines, ["9"])
            let list = screen.app.scrollViews.firstMatch
            let title = screen.app.textFields["Section title"].firstMatch
            for _ in 0..<10 where !screen.line("11").isHittable {
                let top = list.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.2))
                top.drag(to: top.withOffset(CGVector(dx: 0, dy: 160)), speed: 1000)
            }
            title.place(across: 0.1).tap()
            title.typeText("Rents")
            let early = title.value as? String ?? "nil"
            Thread.sleep(forTimeInterval: 3)
            let late = title.value as? String ?? "nil"
            print("TITLE \(turn) read \(early), 3 s later \(late), keyboard \(screen.app.keyboards.firstMatch.exists)")
            print((try? String(contentsOf: trace, encoding: .utf8)) ?? "no trace")
        }
    }
}

enum ProbeOrder { static let titles = 1 }
