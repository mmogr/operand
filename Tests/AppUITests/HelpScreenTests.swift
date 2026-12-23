import Operations
import SwiftUI
import Testing

@testable import AppUI

/// Help draws how a function is defined, then the worked example of every operation of the table, and one
/// entry opened on its own draws its operation's.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct HelpScreenTests {
    @Test func everyOperationsExampleIsDrawnByTheWorksheetsViews() throws {
        #expect(
            HelpEntry.all.map(\.id) == ["Define a function"] + OperationTable.operations.map(\.id.rawValue) + ["Plot"])
        for entry in HelpEntry.all {
            let view = HelpEntryView(entry: entry, pointSize: 22).frame(width: 358)
            let drawn = try #require(ImageRenderer(content: view).cgImage, "\(entry.id)")
            #expect(drawn.width == 358 && drawn.height > 22, "\(entry.id)")
        }
    }

    @Test func helpRenders() {
        #expect(ImageRenderer(content: HelpScreen().frame(width: 390, height: 844)).cgImage != nil)
    }
}
