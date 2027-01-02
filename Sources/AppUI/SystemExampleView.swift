import Editor
import ExpressionCore
import SwiftUI

/// Help's entry on equations that are solved together: two of them in their brace, drawn as a
/// worksheet line is, and how they are typed and solved. Their answer is with Solve's examples.
struct SystemExampleView: View {
    nonisolated static let name = "Solve equations together"
    static let system = Structure.operation(
        .system,
        [
            .operation(.equation, [sum(of: "x", "y", isLess: false), number("3")]),
            .operation(.equation, [sum(of: "x", "y", isLess: true), number("1")]),
        ])
    static let words = """
        Choose the tab Calc, then the key {, and type the first. The key → goes to the next row, and { adds one. The \
        arrow at the end of the line has Solve, which says what it finds, and Other letters… where there are more.
        """

    let pointSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: pointSize / 4) {
            OperationCaption(name: Self.name, replacement: nil)
            if let tree = try? ExpressionTree(writing: Self.system, ids: IdentitySource()) {
                ExpressionView(tree, pointSize: pointSize).allowsHitTesting(false)
            }
            Text(Self.words)
                .font(.callout)
                .foregroundStyle(Quiet.words)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private static func number(_ digits: String) -> Structure { .whole(WholeNumber(digits: digits)!) }

    private static func sum(of first: String, _ second: String, isLess: Bool) -> Structure {
        let other = Structure.name(Name(second)!)
        let less = Structure.whole(WholeNumber(digits: "1", isNegative: true)!)
        return .operation(.add, [.name(Name(first)!), isLess ? .operation(.mul, [less, other]) : other])
    }
}
