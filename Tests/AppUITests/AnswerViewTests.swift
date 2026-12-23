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
}
