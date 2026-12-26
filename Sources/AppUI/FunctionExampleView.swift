import Editor
import ExpressionCore
import SwiftUI

/// Help's entry on a function of one's own: a definition, and a call of it
/// with its answer, drawn as a worksheet line is, and
/// where the key that starts one is.
struct FunctionExampleView: View {
    nonisolated static let name = "Define a function"
    static let definition = Structure.operation(
        .define,
        [
            .function(Name("f")!, [.name(Name("x")!)]),
            .operation(.pow, [.name(Name("x")!), .whole(WholeNumber(digits: "2")!)]),
        ])
    static let call = Structure.function(Name("f")!, [.whole(WholeNumber(digits: "2")!)])
    static let answer = Structure.whole(WholeNumber(digits: "4")!)

    let pointSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: Self.name, replacement: nil)
            expression(Self.definition)
            HStack {
                expression(Self.call)
                Spacer(minLength: pointSize)
                expression(Self.answer)
            }
            Text("On an empty line, choose the tab Calc, then f(x) :=. Lines below it can use f.")
                .font(.callout)
                .foregroundStyle(Quiet.words)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func expression(_ structure: Structure) -> some View {
        if let tree = try? ExpressionTree(writing: structure, ids: IdentitySource()) {
            ExpressionView(tree, pointSize: pointSize).allowsHitTesting(false)
        }
    }
}
