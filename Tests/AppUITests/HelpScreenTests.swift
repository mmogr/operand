import Operations
import SwiftUI
import Testing

@testable import AppUI

/// Help draws the worked example of every operation of the table, and one
/// entry opened on its own draws its operation's.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct HelpScreenTests {
    @Test func everyOperationsExampleIsDrawnByTheWorksheetsViews() throws {
        for operation in OperationTable.operations {
            let view = WorkedExampleView(operation: operation, pointSize: 22).frame(width: 358)
            let drawn = try #require(ImageRenderer(content: view).cgImage, "\(operation.id)")
            #expect(drawn.width == 358 && drawn.height > 22, "\(operation.id)")
        }
    }

    @Test func helpRenders() {
        #expect(ImageRenderer(content: HelpScreen().frame(width: 390, height: 844)).cgImage != nil)
    }
}
