import XCTest

/// What a touch does while a section's title is typed.
@MainActor final class TitleTouchTests: TouchTestCase {
    /// Above the system's keyboard a closed phone has no room for all of the
    /// bar's items, so Graph is in its menu while a title is typed. On its side
    /// the bar has the menu alone, title or not, so the rest is in that too.
    /// A phone that does not fold has the bar across the top, where that
    /// keyboard takes no room from it, so Graph stays in the bar, the menu has
    /// no Graph, and Graph is chosen in the bar. The test goes by where the bar
    /// is (`graphStays`) and holds the one or the other.
    /// The menu goes as something is chosen from it, and by no tap beside it,
    /// which did not always put it away on a slow machine. Graph chosen while a
    /// title is typed ends the title, which keeps what was typed, and the
    /// system's keyboard goes, so the keypad has its place to itself once the
    /// graph is put away.
    func testTheBarsMenuOpensWhileATitleIsTyped() {
        let screen = Screen(worksheet: worksheet, opening: ["1"], ["2"], opensMenus: true)
        let keyboard = screen.app.keyboards.firstMatch
        let graphHasRoom = screen.graphButton.waitForExistence(timeout: 5)
        let graphStays = screen.barIsAcrossTheTop
        typeATitle(on: screen, graphStays: graphStays)
        for turn in 1...2 {
            openTheMenu(of: screen, turn: turn, graphStays: graphStays)
            screen.press("Clear worksheet")
            screen.expect(screen.text("This removes 2 lines."), "Clear worksheet asks first, turn \(turn)")
            screen.press("Cancel")
            screen.expect(keyboard, "the title is typed still after Cancel, turn \(turn)")
            if graphStays { screen.expect(screen.graphButton, "Graph is in the bar still, turn \(turn)") }
        }
        screen.line("2").tap()
        if graphHasRoom { screen.expect(screen.graphButton, "Graph is in the bar once the title is typed") }
        typeATitle(on: screen, graphStays: graphStays)
        screen.app.typeText("Rents")
        if graphStays {
            screen.graphButton.tap()
        } else {
            openTheMenu(of: screen, turn: 3, graphStays: graphStays)
            screen.press("Graph")
        }
        screen.expect(screen.graph, "Graph in the \(graphStays ? "bar" : "menu") shows the graph")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "Graph left the title half typed")
        let title = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title' AND value == 'Rents'"))
        screen.expect(title.firstMatch, "the title is kept as it was typed")
        if graphHasRoom {
            screen.expect(screen.graphButton, "Graph is in the bar once it has ended the title")
            screen.graphButton.tap()
        } else {
            screen.press(Screen.menu, "Graph")
        }
        screen.expect(screen.key("execute"), "the keypad is back once the graph is put away")
        XCTAssertFalse(keyboard.exists, "The system's keyboard came back with the keypad")
    }

    /// Taps the first title, and holds that the system's keyboard comes, and
    /// that Graph is in the bar then where it stays there, and out of it where
    /// it does not.
    private func typeATitle(on screen: Screen, graphStays: Bool) {
        screen.app.textFields["Section title"].firstMatch.place(across: 0.1).tap()
        screen.expect(screen.app.keyboards.firstMatch, "a tap on a title brings up the system's keyboard")
        if graphStays {
            screen.expect(screen.graphButton, "Graph stays in a bar across the top while a title is typed")
        } else {
            XCTAssertTrue(screen.graphButton.waitForNonExistence(timeout: Screen.patience), "Graph is in the bar still")
        }
    }

    /// Opens the bar's menu, and holds that it has Help, Undo where the bar
    /// has none, and Graph just where the bar has none, and that the title is
    /// typed still.
    private func openTheMenu(of screen: Screen, turn: Int, graphStays: Bool) {
        let undoIsInTheBar = screen.key("Undo").exists
        screen.press(Screen.menu)
        if !undoIsInTheBar { screen.expect(screen.key("Undo"), "the bar's menu has Undo, turn \(turn)") }
        screen.expect(screen.key("Help"), "the bar's menu has Help, turn \(turn)")
        if graphStays {
            XCTAssertFalse(screen.key("Graph").exists, "The menu has Graph, and so has the bar, turn \(turn)")
        } else {
            screen.expect(screen.key("Graph"), "and Graph, turn \(turn)")
        }
        XCTAssertTrue(screen.app.keyboards.firstMatch.exists, "The menu ended the title")
    }

    /// With the graph in the keypad's place and few lines, which are at the end of
    /// their list, the system's keyboard comes over the graph and no title moves,
    /// the first or the last, nor does one once it is typed.
    func testATitleStaysWhereItIsWithTheGraphShown() {
        let screen = Screen(worksheet: worksheet, opening: ["1", "2", "3"], ["4"])
        screen.expectAnswers(4)
        screen.graphButton.tap()
        screen.expect(screen.graph, "Graph shows the graph")
        typeTheTitles(["Rents", "Loans"], on: screen)
        screen.expect(screen.graph, "the graph is shown still")
    }

    /// The same with the keypad shown, which goes and comes back: for lines a little
    /// taller than their list on a small phone, and for two that leave room over them.
    func testATitleStaysWhereItIsWithTheKeypadShown() {
        for sections in [[["1", "2", "3"], ["4"]], [["1"], ["2"]]] {
            let screen = Screen(worksheet: worksheet, opening: sections[0], sections[1])
            screen.expectAnswers(sections.joined().count)
            typeTheTitles(["Rents", "Loans"], on: screen)
            screen.expect(screen.key("execute"), "the keypad is back")
            screen.app.terminate()
        }
    }

    /// Types `words` as the titles, from the first, and holds that each title is where
    /// it was as it is typed and after Return.
    private func typeTheTitles(_ words: [String], on screen: Screen) {
        let keyboard = screen.app.keyboards.firstMatch
        let titles = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title'"))
        for (index, words) in words.enumerated() {
            let title = titles.element(boundBy: index)
            let untouched = title.frame.minY
            title.place(across: 0.1).tap()
            screen.expect(keyboard, "a tap on a title brings up the system's keyboard")
            screen.app.typeText(words)
            screen.expectTyped(words, in: title)
            XCTAssertEqual(title.frame.minY, untouched, accuracy: 1, "\(words) is not where it was as it is typed")
            screen.endTyping()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "Return left the keyboard up")
            XCTAssertEqual(title.frame.minY, untouched, accuracy: 1, "\(words) is not where it was once it is typed")
        }
    }

    /// How large the letters of `words`, all a title says, are drawn, 1 at full
    /// size: how wide what is white in the title's row is beside how wide the words
    /// are in the font of a headline. The row's height does not say it, as the field
    /// keeps that while it is typed in, whatever its letters. The arrow, the caret
    /// and the rule are not white.
    private func size(of words: String, in title: XCUIElement, textIsLargest: Bool) throws -> Double {
        let picture = title.screenshot().image
        let image = try XCTUnwrap(picture.cgImage, "The title has no picture")
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        try XCTUnwrap(context).draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let white = stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0..<$0 + 3].allSatisfy { $0 > 180 } }
            .map { $0 / 4 % image.width }
        let (first, last) = (try XCTUnwrap(white.min(), "The title has no letter"), white.max() ?? 0)
        let largest = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let font = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: textIsLargest ? largest : nil)
        let full = (words as NSString).size(withAttributes: [.font: font]).width
        return Double(last - first + 1) / picture.scale / full
    }

    /// Types `fits`, which has room in the row, and `more`, with which it takes more,
    /// and opens the worksheet again. The title is the last, which is in sight over
    /// the system's keyboard. A letter begins and ends a little inside its width.
    private func holdTheSizeOfATitle(_ fits: String, more: String, textIsLargest: Bool) throws -> Screen {
        let screen = Screen(worksheet: worksheet, opening: ["1"], ["2"], textIsLargest: textIsLargest)
        let titles = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title'"))
        let title = titles.matching(NSPredicate(format: "value == %@", fits)).firstMatch
        func expectFullSize(_ when: String, line: UInt = #line) throws {
            XCTAssertEqual(
                try size(of: fits, in: title, textIsLargest: textIsLargest), 0.985, accuracy: 0.025,
                "A title that fits is not at its full size \(when)", line: line)
        }
        // Past the arrow, which has more of the row in larger text.
        titles.element(boundBy: titles.count - 1).place(across: 0.3).tap()
        screen.expect(screen.app.keyboards.firstMatch, "a tap on a title brings up the system's keyboard")
        screen.app.typeText(fits)
        screen.expect(title, "the title is typed")
        try expectFullSize("as it is typed")
        let row = title.frame.height
        screen.app.typeText(more)
        let longer = titles.matching(NSPredicate(format: "value == %@", fits + more)).firstMatch
        screen.expect(longer, "more of the title is typed")
        XCTAssertGreaterThan(longer.frame.height, row * 1.8, "A title wider than its row is not on more rows")
        screen.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: more.count))
        screen.expect(title, "what does not fit is deleted")
        try expectFullSize("once what did not fit is deleted")
        screen.endTyping()
        screen.expect(screen.key("execute"), "the keypad comes back once the title is typed")
        try expectFullSize("once it is typed")
        let file = worksheet.appending(path: "Worksheet.json")
        let isSaved = NSPredicate { _, _ in
            (try? String(contentsOf: file, encoding: .utf8))?.contains("\"\(fits)\"") == true
        }
        let saved = XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: isSaved, object: nil)], timeout: Screen.patience)
        XCTAssertEqual(saved, .completed, "The title was not saved")
        screen.app.terminate()
        let again = Screen(Screen.launched(on: worksheet, opening: [], textIsLargest: textIsLargest))
        again.expect(title, "the title is there as the worksheet opens")
        try expectFullSize("as the worksheet opens")
        return again
    }

    func testATitleThatFitsItsRowIsAtItsFullSize() throws {
        let title = "Loan repayments"
        let screen = try holdTheSizeOfATitle(title, more: " over thirty years at two rates", textIsLargest: false)
        let field = screen.app.textFields.matching(NSPredicate(format: "value == %@", title)).firstMatch
        let start = field.frame.minX
        field.place(across: 1).withOffset(CGVector(dx: 40, dy: 0)).tap()
        screen.expect(screen.text("1 line folded"), "a tap beside a title folds its section")
        XCTAssertEqual(field.frame.minX, start, accuracy: 0.1, "The title moved as its section was folded")
    }

    /// A title too long for its row, in the largest text: it is on more rows, whose
    /// letters are as wide as it is typed as once it is, its end is in sight as it is
    /// typed, and Return in the middle of it ends it and leaves it whole.
    func testALongTitleInTheLargestTextIsAsItIsTypedOnceItIsTyped() throws {
        let words = "Loans at two rates"
        let screen = Screen(worksheet: worksheet, opening: ["1"], ["2"], textIsLargest: true)
        let (lines, keyboard) = (screen.app.scrollViews.firstMatch, screen.app.keyboards.firstMatch)
        let titles = screen.app.textFields.matching(NSPredicate(format: "label == 'Section title'"))
        titles.element(boundBy: titles.count - 1).place(across: 0.3).tap()
        screen.expect(keyboard, "a tap on a title brings up the system's keyboard")
        screen.app.typeText(words)
        let title = titles.matching(NSPredicate(format: "value == %@", words)).firstMatch
        screen.expect(title, "the title is typed")
        XCTAssertLessThanOrEqual(title.frame.maxY, lines.frame.maxY, "The end of the title is out of sight")
        let (typed, height) = (try size(of: words, in: title, textIsLargest: true), title.frame.height)
        for turn in 1...2 {
            screen.endTyping()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: Screen.patience), "Return left the keyboard up")
            screen.expect(title, "the title is as it was typed")
            XCTAssertEqual(title.frame.height, height, accuracy: 2, "The title is on more rows or fewer")
            XCTAssertEqual(
                try size(of: words, in: title, textIsLargest: true), typed, accuracy: 0.01,
                "The letters are another size once the title is typed")
            guard turn == 1 else { break }
            title.place(across: 0.3).tap()
            screen.expect(keyboard, "a tap in the middle of the title brings the keyboard back")
        }
    }

    func testATitleThatFitsItsRowIsAtItsFullSizeInTheLargestText() throws {
        _ = try holdTheSizeOfATitle("Loans", more: " over thirty years", textIsLargest: true)
    }

    /// The system's keyboard, which types a title, takes room from the lines, and
    /// the keypad, which does not, gives them its own until the title is typed.
    func testATitleIsShownWhileItIsTypedFarFromTheEditedLine() {
        let screen = Screen(worksheet: worksheet, opening: (11...24).map(String.init), ["9"])
        let lines = screen.app.scrollViews.firstMatch
        let title = screen.app.textFields["Section title"].firstMatch
        for _ in 0..<10 where !screen.line("11").isHittable {
            let top = lines.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.2))
            top.drag(to: top.withOffset(CGVector(dx: 0, dy: 160)), speed: 1000)
        }
        let untouched = title.frame.midY
        // Its words, as a tap on the rule beside them folds the section.
        title.place(across: 0.1).tap()
        title.typeText("Rents")
        screen.expectTyped("Rents", in: title)
        screen.expectTouch(on: title, "The title is out of view while it is typed")
        XCTAssertEqual(
            title.frame.midY, untouched, accuracy: 1, "The title is not where it was before the tap and the keyboard")
        let seven = screen.key("7")
        XCTAssertTrue(seven.waitForNonExistence(timeout: Screen.patience), "The keypad is drawn while a title is typed")
        screen.endTyping()
        screen.expect(seven, "the keypad comes back once the title is typed")
        XCTAssertEqual(title.frame.midY, untouched, accuracy: 1, "The lines moved as the keypad came back")
        screen.press("7")
        screen.expect(screen.line("97"), "a key types in the edited line")
        screen.expectTouch(on: screen.line("97"), "A key did not show the edited line")
    }
}
