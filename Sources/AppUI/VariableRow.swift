import Editor
import SwiftUI
import Worksheet

/// A name in the Variables panel with its value, in the form its line is turned
/// to, or why it has none. A number wider than the row is its decimal instead, and
/// `needsDecimal` is sent where there is none of it yet, to be asked for. What the
/// line says of its answer, as where it holds, is beneath the value.
///
/// It is one button, `choose`, and not another in it that turns the value.
struct VariableRow: View {
    let variable: Variable
    let needsDecimal: () -> Void
    let choose: () -> Void
    /// The size of a name and of its value, in points at the default text size.
    private static let pointSize = 20.0
    @TextScale private var textScale
    /// Whether the value is wider than the row leaves it.
    @State private var isTooWide = false

    var body: some View {
        Button(action: choose) {
            HStack {
                Text(Self.title(variable)).font(.system(size: Self.pointSize * textScale, design: .serif)).italic()
                // So that a value as wide as the row does not read as one with the name.
                Spacer(minLength: Self.pointSize * textScale / 2)
                if let sentence = variable.sentence {
                    SaidOfALine(sentence)
                } else {
                    AnswerView(
                        form: variable.value, sentence: nil, remark: variable.remark, condition: variable.condition,
                        wholeNumber: variable.wholeNumber,
                        instead: variable.isExactNumber ? .init(form: variable.decimal) { fit($0) } : nil,
                        pointSize: Self.pointSize, turn: nil)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.title(variable)))
        .accessibilityValue(Text(Self.spoken(variable, isTooWide: isTooWide)))
        .accessibilityHint(Text("Shows the line that defines it."))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, choose)
        .accessibilityIdentifier("variable \(variable.name.text)")
    }

    private func fit(_ isTooWide: Bool) {
        self.isTooWide = isTooWide
        if isTooWide, variable.decimal == nil { needsDecimal() }
    }

    /// The name, and a function's with its parameters: `f(x)`.
    static func title(_ variable: Variable) -> String {
        guard !variable.parameters.isEmpty else { return variable.name.text }
        return "\(variable.name.text)(\(variable.parameters.map(\.text).joined(separator: ", ")))"
    }

    /// What VoiceOver reads after the name: its value as it is shown and what is
    /// beneath it, or why it has none.
    nonisolated static func spoken(_ variable: Variable, isTooWide: Bool = false) -> String {
        if let sentence = variable.sentence { return sentence }
        guard let value = variable.value else { return "" }
        let form = isTooWide && variable.isExactNumber ? variable.decimal ?? value : value
        return AnswerView.spoken(
            form, remark: variable.remark, condition: variable.condition, wholeNumber: variable.wholeNumber)
    }
}
