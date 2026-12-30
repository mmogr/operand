import EngineInterface
import ExpressionCore
import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// Where a list of solutions is on one row and where each has its own.
@MainActor struct AnswerRowsTests {
    private static func list(_ items: String...) throws -> AnswerForm {
        AnswerForm(content: .list(try items.map(SessionTests.tree)), isApproximate: false)
    }

    private static func roots() throws -> AnswerForm {
        try list(#"["eq","x",["neg",["sqrt",2]]]"#, #"["eq","x",["sqrt",2]]"#)
    }

    /// How large an answer is in a row `width` points wide, or with all the room it
    /// asks for.
    private static func size(
        _ form: AnswerForm, in width: CGFloat? = nil, remark: EngineResult.Remark = [], pointSize: Double = 20
    ) throws -> CGSize {
        var size = CGSize.zero
        let view = AnswerView(
            form: form, sentence: nil, remark: remark,
            reach: TouchReach.ofAnswer(pointSize: pointSize, side: pointSize / 3), pointSize: pointSize
        ) {}
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        let content = view.frame(width: width, alignment: .trailing)
        _ = try #require(ImageRenderer(content: content).cgImage)
        return size
    }

    @Test func solutionsThatFitAreOnOneRowAndOthersEachOnTheirOwn() throws {
        let form = try Self.roots()
        let row = try Self.size(form)
        let fits = try Self.size(form, in: row.width)
        #expect(fits == row, "Two that fit are not on one row")
        let rows = try Self.size(form, in: row.width - 2)
        #expect(rows.height > 2 * row.height && rows.width < row.width * 0.75)
        // One too wide by itself has the width of its row, and scrolls.
        let long = try Self.list(#"["eq","x",123456789012]"#, #"["eq","x",2]"#)
        let (wide, narrow) = (try Self.size(long, in: 160), try Self.size(long, in: 100))
        #expect(wide.width < 160 && narrow.width == 100 && narrow.height == wide.height)
    }

    /// At none of these sizes is a row that has just the width it asked for taken
    /// for too wide, as by what is lost in adding widths up.
    @Test func aRowThatHasTheWidthItAskedForFits() throws {
        let form = try Self.roots()
        for pointSize in stride(from: 16.0, through: 32, by: 0.13) {
            let row = try Self.size(form, pointSize: pointSize)
            #expect(try Self.size(form, in: row.width, pointSize: pointSize).height == row.height, "\(pointSize)")
        }
    }

    @Test func solutionsThatAreRoundedAndTheNumbersLeftOutAreOnRowsToo() throws {
        let name = try SessionTests.tree(#""x""#)
        let value = try SessionTests.tree("2")
        let rounded = AnswerForm(
            content: .solutions(Array(repeating: .rounded(name, value), count: 3)), isApproximate: true)
        let row = try Self.size(rounded)
        #expect(try Self.size(rounded, in: row.width - 2).height > 3 * row.height)
        // The sentence is above both, and has no count in it.
        let led = try Self.size(Self.roots(), remark: [.everyNumberExcept])
        let rows = try Self.size(Self.roots(), in: led.width - 2, remark: [.everyNumberExcept])
        #expect(rows.height > led.height)
    }

    @Test func aListOnRowsSaysHowManyItHolds() throws {
        let roots = try Self.roots()
        #expect(AnswerView.counted(roots, []) == "2 solutions")
        #expect(AnswerView.counted(roots, [.notWhereItDividesByZero]) == "2 solutions")
        #expect(AnswerView.counted(roots, [.realSolutionsOnly]) == "2 solutions listed")
        #expect(AnswerView.counted(roots, [.othersLeftOut]) == "2 solutions listed")
        #expect(AnswerView.counted(roots, [.anyWholeNumber]) == "2 families of solutions")
        #expect(
            AnswerView.counted(roots, [.anyWholeNumberButZero, .realSolutionsOnly])
                == "2 families of solutions listed")
        #expect(AnswerView.counted(try Self.list("1", "2", "2"), []) == "3 values")
        #expect(AnswerView.count(AnswerForm(content: .text("0.5"), isApproximate: false)) == 1)
    }
}
