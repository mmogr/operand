import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// How a number that is written as text is drawn and read.
@MainActor struct AnswerViewTests {
    @Test func aNegativeDecimalIsDrawnWithAMinusSignAndReadAsItIsWritten() {
        #expect(AnswerView.typeset("-1.414213562") == "−1.414213562")
        #expect(AnswerView.typeset("-1.5×10^-35") == "−1.5×10^−35")
        #expect(AnswerView.typeset("3 1/2") == "3 1/2")
        let form = AnswerForm(content: .text("-1.414213562"), isApproximate: true)
        #expect(AnswerView.spoken(form) == "approximately -1.414213562")
    }

    /// So a line's row is no taller once its decimal comes than it is as it is typed.
    @Test func aNumberWrittenAsTextIsAsTallAsTheDigitsOfMaths() throws {
        func height(_ content: AnswerForm.Content, isApproximate: Bool) throws -> Int {
            let form = AnswerForm(content: content, isApproximate: isApproximate)
            let view = AnswerView(form: form, sentence: nil, pointSize: 27, turn: nil)
            return try #require(ImageRenderer(content: view.frame(width: 300)).cgImage).height
        }
        let digits = try height(.maths(try SessionTests.tree("14")), isApproximate: false)
        #expect(try abs(height(.text("1.414213562"), isApproximate: true) - digits) <= 1)
        #expect(try abs(height(.text("9.332621544×10^157"), isApproximate: true) - digits) <= 1)
    }
}
