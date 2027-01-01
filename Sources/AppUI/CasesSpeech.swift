import EngineInterface
import ExpressionCore
import Worksheet

/// How an answer of cases is read out, and how many solutions are said to be in one.
extension CasesForm {
    /// The cases that are shown, one after another, and that there are others: what is
    /// said as the answer comes, and of a value in a row that cannot open them.
    var spokenForm: String {
        let rest: String? =
            if !others.isEmpty { Said.thereAreOtherCases } else { leavesSomeOut ? Said.otherCasesNotGiven : nil }
        // An answer that is one solution alone is read as any other answer is, with no stop.
        guard shown.count > 1 || rest != nil else { return shown[0].spokenForm }
        return (shown.map { $0.spokenForm.ended } + [rest].compactMap(\.self)).joined(separator: " ")
    }
}

extension CaseForm {
    /// The case whole, where it holds first: "Where k is equal to 2. x equals 1 minus t,
    /// y equals t. Here t is any number."
    var spokenForm: String {
        let first = condition?.spoken(as: Said.whereOneHoldsSpoken)
        let said = remark.isEmpty ? nil : AnswerView.text(remark, nil)
        var answer: String
        switch content {
        case .sentence(let sentence): answer = sentence
        case .solutions(let solutions):
            answer = solutions.indices.map { index in
                guard index > 0, let mark = separator(before: index) else { return solutions[index].spokenForm }
                return (mark == "," ? ", " : mark == Said.orElse ? ", or " : " \(mark) ") + solutions[index].spokenForm
            }.joined()
        }
        if remark.leads { answer = "\(said ?? "") \(answer)." }
        let after = (remark.leads ? [] : [said].compactMap(\.self)) + numbers
        guard first != nil || !after.isEmpty else { return answer }
        return ([first].compactMap(\.self) + [answer.ended] + after).joined(separator: " ")
    }

    var count: Int { if case .solutions(let solutions) = content { solutions.count } else { 0 } }

    /// What goes before the solution at `index`, which is not the first: "or" where any of
    /// them may be the one, and a comma between values, or with "and" before the last in a
    /// sentence that says of what is listed that it is none.
    func separator(before index: Int) -> String? {
        guard case .solutions(let solutions) = content, solutions.indices.contains(index), index > 0 else {
            return nil
        }
        if remark.leads { return index == solutions.count - 1 ? Said.and : "," }
        return solutions[index].isOfAnUnknown ? Said.orElse : ","
    }

    /// What is said above solutions on rows of their own: "2 solutions".
    var counted: String {
        guard case .solutions(let solutions) = content else { return "" }
        let isListed = !remark.kinds.isDisjoint(with: [.realSolutionsOnly, .othersLeftOut])
        let name =
            if !numbers.isEmpty || solutions.contains(where: { !$0.held.isEmpty }) {
                "families of solutions"
            } else {
                solutions.allSatisfy(\.isOfAnUnknown) ? "solutions" : "values"
            }
        return "\(solutions.count) \(name)" + (isListed ? " listed" : "")
    }
}

extension SolutionForm {
    /// "x equals 3 minus t, y equals t, for which t is less than or equal to 3".
    fileprivate var spokenForm: String {
        let given = parts.map(\.spokenForm).joined(separator: ", ")
        guard !held.isEmpty else { return given }
        return "\(given), \(Said.ofANumberSpoken) " + held.map(\.spokenForm).joined(separator: " \(Said.and) ")
    }
}

extension SolutionForm.Part {
    /// "x approximately 1 point 5", or, of a stretch, "1 is less than x, which is less
    /// than approximately 1 point 5", as a line that is one is read.
    fileprivate var spokenForm: String {
        var signs = 0
        return pieces.reduce("") { said, piece in
            switch piece {
            case .maths(let tree): return said + tree.spokenForm() + " "
            case .approximately: return said + "approximately "
            case .sign(let relation):
                signs += 1
                return (signs > 1 ? said.dropLast() + ", which " : said) + relation.spokenForm() + " "
            }
        }.trimmingCharacters(in: .whitespaces)
    }
}

extension String {
    /// It with a full stop, where it has none.
    fileprivate var ended: String { hasSuffix(".") ? self : self + "." }
}
