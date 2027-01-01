import EngineInterface
import ExpressionCore
import Worksheet

extension AnswerView {
    /// How many items `form` lists, one for a form that is no list.
    nonisolated static func count(_ form: AnswerForm) -> Int {
        switch form.content {
        case .maths, .text, .cases: 1
        case .list(let trees): trees.count
        case .solutions(let solutions): solutions.count
        }
    }

    /// What is said above a list whose items are on rows of their own: "3 solutions",
    /// or "3 values" where they are no equations, as eigenvalues are. A family is no
    /// one solution, and where `remark` says that there are others these are the ones
    /// "listed".
    nonisolated static func counted(_ form: AnswerForm, _ remark: EngineResult.Remark) -> String {
        let isListed = !remark.kinds.isDisjoint(with: [.realSolutionsOnly, .othersLeftOut])
        let name =
            if !remark.kinds.isDisjoint(with: [.anyWholeNumber, .anyWholeNumberButZero]) {
                "families of solutions"
            } else if case .list(let trees) = form.content, !trees.allSatisfy(\.isAnEquation) {
                "values"
            } else {
                "solutions"
            }
        return "\(count(form)) \(name)" + (isListed ? " listed" : "")
    }
}

extension ExpressionTree {
    fileprivate var isAnEquation: Bool { root.nodes.contains { $0.kind == .equals } }
}
