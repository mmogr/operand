import Editor
import ExpressionCore
import SwiftUI

/// Help's entry on a function of one's own: a definition, which says that it is
/// one, and a call of it with its answer, drawn as a worksheet line is, and
/// where the key that types `f(x)` is.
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

    /// What a line that is the definition says (`Line.sentence`).
    static let definitionSays = "defines f"
    static let words = """
        Choose the tab Calc, then the key f(x), and type = and what f is. Lines below it can use f. Another f(x) = \
        below it is an equation, and says so. A press held on the key f(x) offers g(x) and h(x).
        """

    let pointSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: Self.name, replacement: nil)
            line(Self.definition) { Text(Self.definitionSays).font(.callout).foregroundStyle(Quiet.words) }
            line(Self.call) { expression(Self.answer) }
            Text(Self.words)
                .font(.callout)
                .foregroundStyle(Quiet.words)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func line(_ structure: Structure, @ViewBuilder answer: () -> some View) -> some View {
        LineAndAnswer(
            gap: pointSize, spacing: TouchReach.between(pointSize: pointSize), wraps: nil, end: 0, isEdited: false
        ) {
            expression(structure)
            answer()
        }
    }

    @ViewBuilder private func expression(_ structure: Structure) -> some View {
        if let tree = try? ExpressionTree(writing: structure, ids: IdentitySource()) {
            ExpressionView(tree, pointSize: pointSize).allowsHitTesting(false)
        }
    }
}
