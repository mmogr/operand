import XCTest

/// How large the maths is at the reader's text size.
@MainActor final class TextSizeTouchTests: TouchTestCase {
    /// How wide a line of four digits is with the app's text at `size`.
    private func width(at size: UIContentSizeCategory) -> Double {
        let app = Screen.operand
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", size.rawValue]
        app.launchEnvironment["OPERAND_WORKSHEET_FOLDER"] = worksheet.path(percentEncoded: false)
        app.launch()
        let screen = Screen(app)
        let line = screen.line("1234")
        screen.expect(line, "the line is on screen")
        return line.frame.width
    }

    /// The largest size there is without the accessibility sizes is a fifth larger
    /// than the usual one. In steps of a third the maths would be a third larger,
    /// and in steps of a half no larger.
    func testTheMathsGrowsWithTheTextAndNotInSteps() throws {
        try SavedLines([["1234"]]).save(in: worksheet)
        let sizes = [UIContentSizeCategory.large, .extraExtraExtraLarge]
        let widths = sizes.map(width)
        let system = sizes.map {
            UIFontMetrics(forTextStyle: .title2)
                .scaledValue(for: 1000, compatibleWith: UITraitCollection(preferredContentSizeCategory: $0))
        }
        XCTAssertEqual(
            widths[1] / widths[0], system[1] / system[0], accuracy: 0.02, "The maths does not grow with the text")
    }
}
