import EngineInterface
import ExpressionCore

/// An answer that is no one form of maths, as it is shown: cases, each with where it
/// holds and what is so there, or one with several unknowns, a stretch of values or
/// numbers left free.
///
/// The usual case is the one that asks only ≠, <, >, ≤ or ≥ of the letters, as it holds
/// at most of their values. It is shown, with where it holds, and the others can be. Where
/// no case is so, or more than one is, all are shown. So no case is left out unsaid.
public struct CasesForm: Hashable, Sendable {
    /// Those shown at once: the usual one, or all.
    public let shown: [CaseForm]
    /// The others, in the order the engine gave them; none where all are shown.
    public let others: [CaseForm]
    /// Whether there are some that the engine did not work out.
    public let leavesSomeOut: Bool

    /// Whether anything in it is rounded.
    var isApproximate: Bool { (shown + others).contains(where: \.isApproximate) }

    /// The forms of an answer that `EngineResult.forms` has none of: exact, and then,
    /// once they are asked for, with every decimal there is. None where a part of it
    /// cannot be written, or there are not so many letters as numbers in it: it is all
    /// of the answer or none of it.
    static func forms(of result: EngineResult, avoiding used: Set<Name>) -> [AnswerForm] {
        guard result.sentence == nil, result.forms.isEmpty else { return [] }
        let numbers = result.numbers
        guard let letters = Name.forNumbers(free: numbers.free, whole: numbers.whole, avoiding: used) else { return [] }
        let turns = result.cases.map { if case .forms(let forms, _, _) = $0.content { forms.count } else { 1 } }.max()
        let forms = (0..<(turns ?? 1)).compactMap { turn -> AnswerForm? in
            CasesForm(result, turned: turn, letters: letters).map {
                AnswerForm(content: .cases($0), isApproximate: $0.isApproximate)
            }
        }
        return forms.count == turns ? forms : []
    }

    private init?(_ result: EngineResult, turned turn: Int, letters: (free: [Name], whole: [Name])) {
        let cases = result.cases.compactMap { CaseForm($0, turned: turn, letters: letters) }
        guard cases.count == result.cases.count else { return nil }
        let usual = result.cases.indices.filter { result.cases[$0].condition?.asksForNoOneValue ?? true }
        if usual.count == 1, cases.count > 1 {
            (shown, others) = ([cases[usual[0]]], cases.indices.filter { $0 != usual[0] }.map { cases[$0] })
        } else {
            (shown, others) = (cases, [])
        }
        leavesSomeOut = !result.isWhole
    }
}

extension EngineResult.Condition {
    /// Whether all it asks is ≠, <, >, ≤ or ≥, and it says so of every letter it is of.
    fileprivate var asksForNoOneValue: Bool { some.isEmpty && !statements.contains { $0.relations == [.equal] } }
}

/// One case of an answer, as it is shown.
public struct CaseForm: Hashable, Sendable {
    /// Where it holds, or `nil` for one that does always.
    public let condition: ConditionForm?
    public let content: Content
    /// What is said beside its solutions.
    public let remark: EngineResult.Remark
    /// What the letters for its numbers are, a sentence for each kind: "Here t is any
    /// number." A letter for a number held to something in every solution that has it
    /// is said to be any whole one only, as "for t ≤ 3" says the rest.
    public let numbers: [String]

    public enum Content: Hashable, Sendable {
        /// That there is no solution, or another sentence of `EngineResult.Case.sentences`.
        case sentence(String)
        /// At least one, any of which may be the one, those with no i in them first.
        case solutions([SolutionForm])
    }

    var isApproximate: Bool {
        if case .solutions(let solutions) = content { solutions.contains(where: \.isApproximate) } else { false }
    }

    /// `turn` is which of its forms is shown, and one with no more than the first shows that.
    fileprivate init?(_ one: EngineResult.Case, turned turn: Int, letters: (free: [Name], whole: [Name])) {
        condition = one.condition.map(ConditionForm.init)
        switch one.content {
        case .sentence(let sentence): (content, remark, numbers) = (.sentence(sentence.text), [], [])
        case .forms(let forms, _, let remark):
            let solutions = forms[0].solutions
            let form = turn < forms.count ? forms[turn] : forms[0]
            guard form.solutions.count == solutions.count else { return nil }
            let shown = form.solutions.compactMap {
                SolutionForm($0, isRounded: form.isApproximate, free: letters.free, whole: letters.whole)
            }
            guard shown.count == solutions.count else { return nil }
            let (real, others) = (
                shown.indices.filter { !solutions[$0].holdsI }, shown.indices.filter { solutions[$0].holdsI }
            )
            content = .solutions((real + others).map { shown[$0] })
            self.remark = remark
            numbers = Self.said(of: shown, letters)
        }
    }

    private static func said(of solutions: [SolutionForm], _ letters: (free: [Name], whole: [Name])) -> [String] {
        let free = letters.free.filter { letter in
            solutions.contains { $0.names.contains(letter) && !$0.namesHeld.contains(letter) }
        }
        let whole = letters.whole.filter { letter in solutions.contains { $0.names.contains(letter) } }
        return (free.isEmpty ? [] : [Said.anyNumber(free.map(\.text))])
            + (whole.isEmpty ? [] : [Said.anyWholeNumbers(whole.map(\.text))])
    }
}

/// A solution of a case: `x = 1` and `y = 2`, which are read as one.
public struct SolutionForm: Hashable, Sendable {
    /// What it gives, one part for each unknown.
    public let parts: [Part]
    /// What the letters for its numbers are held to: `t ≤ 3`.
    public let held: [ConditionForm.Statement]
    /// Whether it gives an unknown, so that another beside it is one "or" the other; and
    /// not a value, as each of the eigenvalues of a matrix is.
    public let isOfAnUnknown: Bool
    fileprivate let names: Set<Name>
    fileprivate let namesHeld: Set<Name>

    /// What is drawn side by side for a part, on one baseline: the maths of `x = 1`,
    /// or, with a number rounded in it, x, ≈ and 1.414213562, or ≈, 1.414213562, < and x.
    public struct Part: Hashable, Sendable {
        public let pieces: [Piece]
    }

    public enum Piece: Hashable, Sendable {
        case maths(ExpressionTree)
        case sign(Relation)
        /// ≈, before a number that is rounded, or in place of = where it is.
        case approximately
    }

    var isApproximate: Bool { parts.contains { $0.pieces.contains(.approximately) } }

    fileprivate init?(_ solution: Solution, isRounded: Bool, free: [Name], whole: [Name]) {
        let named = solution.parts.map { $0.naming(free: free, whole: whole) }
        parts = named.compactMap { Part($0, isRounded: isRounded) }
        held = solution.held.compactMap { ConditionForm.Statement($0) { $0.naming(free: free, whole: whole) } }
        guard parts.count == named.count, held.count == solution.held.count else { return nil }
        isOfAnUnknown = solution.parts.contains(where: \.isARelation)
        names = Set(named.flatMap(\.names))
        namesHeld = Set(solution.held.flatMap(\.sides).flatMap { $0.naming(free: free, whole: whole).names })
    }
}

extension SolutionForm.Part {
    fileprivate init?(_ part: Structure, isRounded: Bool) {
        guard isRounded, part.holdsDecimal else {
            guard let tree = LineState.tree(part) else { return nil }
            pieces = [.maths(tree)]
            return
        }
        let (sides, signs): ([Structure], [Relation]) =
            if let chain = part.chain {
                (chain.sides, chain.signs.map(Relation.comparison))
            } else if case .operation(let head, let sides) = part, part.isARelation {
                (sides, [head.comparison.map(Relation.comparison) ?? .equal])
            } else {
                ([part], [])
            }
        var pieces: [SolutionForm.Piece] = []
        for (index, side) in sides.enumerated() {
            guard let tree = LineState.tree(side.roundingDecimals()) else { return nil }
            // `x ≈ 1.4` has the one sign, and `x > ≈1.4` both.
            if index > 0, signs[index - 1] != .equal || !side.holdsDecimal { pieces.append(.sign(signs[index - 1])) }
            if side.holdsDecimal { pieces.append(.approximately) }
            pieces.append(.maths(tree))
        }
        self.pieces = pieces
    }
}

extension Solution {
    /// Whether i is in what it gives, so that it is no real one.
    fileprivate var holdsI: Bool { parts.contains { $0.holdsTheImaginaryUnit } }
}

extension Structure {
    fileprivate var isARelation: Bool {
        if case .operation(let head, _) = self { head == .equation || head.comparison != nil } else { false }
    }

    fileprivate var holdsTheImaginaryUnit: Bool {
        switch self {
        case .constant(.imaginaryUnit): true
        case .whole, .decimal, .name, .constant: false
        case .operation(_, let parts), .function(_, let parts): parts.contains(where: \.holdsTheImaginaryUnit)
        case .matrix(let rows): rows.joined().contains(where: \.holdsTheImaginaryUnit)
        }
    }
}
