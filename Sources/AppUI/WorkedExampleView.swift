import Editor
import ExpressionCore
import Operations
import SwiftUI
import Worksheet

/// The worked examples of an operation, drawn by the views a worksheet
/// line is drawn by: the operation's name, the expression, and its answer
/// on the right, or beneath where the two do not fit side by side. What is
/// wider than the space scrolls sideways.
struct WorkedExampleView: View {
    let operation: Operations.Operation
    let pointSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize) {
            ForEach(WorkedExample.examples(of: operation), id: \.self) { example in
                VStack(alignment: .leading, spacing: pointSize / 4) {
                    OperationCaption(name: example.name, replacement: example.replacement)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center) {
                            expression(example.expression)
                            Spacer(minLength: pointSize)
                            answer(example)
                        }
                        VStack(alignment: .leading, spacing: pointSize / 2) {
                            SidewaysScroll { _ in expression(example.expression) }
                            // It scrolls by itself, and is on rows by the width it is given.
                            answer(example)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func expression(_ tree: ExpressionTree) -> some View {
        ExpressionView(tree, pointSize: pointSize).allowsHitTesting(false)
    }

    private func answer(_ example: WorkedExample) -> some View {
        AnswerView(form: example.answer, sentence: nil, isScrolled: true, pointSize: pointSize, turn: nil)
    }
}
