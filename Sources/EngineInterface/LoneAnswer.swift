import ExpressionCore

/// What an answer of one case says, as an app says it that knows of no other: its
/// forms with `Constant.wholeNumber` for any whole number, with what is said of that
/// number beside them as a remark. It is what is shown of an answer, and how a
/// worksheet is saved before version 10 (`SavedForm`), so an answer that can be said
/// so is drawn, read out and saved in one way whichever way the engine gave it.
extension EngineResult {
    /// A result of one form or several, with what is said of any whole number in them
    /// as a remark, and where it holds, if not wherever it has a value. One said to
    /// hold only somewhere is not all there is. A solution given twice is given once.
    public init(
        _ form: Form, otherForms: [Form] = [], check: Check, remark: Remark = [], onlyWhere: Condition? = nil
    ) {
        let isButZero = remark.kinds.contains(.anyWholeNumberButZero)
        let forms = ([form] + otherForms).map {
            Form(
                $0.expression.numberingWholeNumbers(isButZero: isButZero).withEachSolutionOnce,
                isApproximate: $0.isApproximate)
        }
        let said = Remark(remark.kinds.subtracting([.anyWholeNumber, .anyWholeNumberButZero])) ?? []
        self.init(unchecked: [Case(.forms(forms, check, said), where: onlyWhere)], isWhole: onlyWhere == nil)
    }

    /// A result that is one sentence, as that there is no solution.
    public init(_ sentence: Sentence, isWhole: Bool = true) {
        self.init(unchecked: [Case(.sentence(sentence))], isWhole: isWhole)
    }

    /// The forms of the only case, as they are shown; none for an answer of several
    /// cases, or for one that this cannot say: one that has more than one number, or
    /// one left free, unknowns that hold together or a stretch of values. It is all
    /// of the answer or none of it.
    public var forms: [Form] { lone?.forms ?? [] }

    /// How the only case was checked: `unchecked` for an answer of several, which says
    /// it of each.
    public var check: Check { lone?.check ?? .unchecked }

    /// What is said beside the only case, with what is said of any whole number in it;
    /// nothing where `forms` is empty.
    public var remark: Remark { lone?.remark ?? [] }

    /// Where the only case holds.
    public var onlyWhere: Condition? { cases.count == 1 ? cases[0].condition : nil }

    /// The form a name defined as this stands for on the lines below: the first of an
    /// answer that holds always and is all there is. `nil` for any other, as one of
    /// several cases, or one that says where it holds, which the form alone would not:
    /// the name then stands for what was typed.
    public var standsForItsLine: Form? { isWhole && onlyWhere == nil ? forms.first : nil }

    /// The answer with the other forms the engine gave of its only one (`FormsRequest`),
    /// or `nil` where this has others already, or they are of another. One that `forms`
    /// has none of is given its decimals (`AnswerDecimals.swift`).
    public func taking(formsOf found: Self) -> Self? {
        if forms.isEmpty { return takingDecimals(of: found) }
        guard cases.count == 1, case .forms(let held, let check, let remark) = cases[0].content, held.count == 1,
            found.cases.count == 1, case .forms(let all, _, _) = found.cases[0].content, all.first == held.first
        else { return nil }
        return Self(unchecked: [Case(.forms(all, check, remark), where: cases[0].condition)], isWhole: isWhole)
    }

    /// The sentence that is all of the answer.
    public var sentence: Sentence? {
        guard cases.count == 1, cases[0].condition == nil, case .sentence(let sentence) = cases[0].content else {
            return nil
        }
        return sentence
    }

    /// Whether some case lists what the engine did not check.
    public var holdsUnchecked: Bool {
        cases.contains { if case .forms(_, .unchecked, _) = $0.content { true } else { false } }
    }

    private struct Lone {
        let forms: [Form]
        let check: Check
        let remark: Remark
    }

    private var lone: Lone? {
        guard cases.count == 1, case .forms(let held, let check, let said) = cases[0].content else { return nil }
        let read = held.map { $0.expression.withWholeNumbersAsConstants }
        guard let first = read.first, let first, read.allSatisfy({ $0?.kind == first.kind }) else { return nil }
        let kinds = first.kind.map { said.kinds.union([$0]) } ?? said.kinds
        guard let remark = Remark(kinds) else { return nil }
        let forms = zip(held, read).compactMap { form, read in
            read.map { Form($0.structure, isApproximate: form.isApproximate) }
        }
        return Lone(forms: forms, check: check, remark: remark)
    }

    /// An answer to `request` that a worksheet of a version before 10 holds, or the
    /// engine's to a version of its reply before 6: what such a one does not say. One to
    /// an equation with another letter is not known to be all there is.
    public func saidBefore(of request: EngineRequest) -> Self {
        cases.count == 1 && !request.letters.isEmpty ? Self(unchecked: cases, isWhole: false) : self
    }

    /// Whether `saidBefore(of:)`, given what this says as an answer of one case, gives
    /// this again: whether a worksheet may be saved with it in a version before 10.
    public func isSaidBefore(of request: EngineRequest) -> Bool {
        if let sentence { return Self(sentence).saidBefore(of: request) == self }
        guard let first = forms.first, onlyWhere?.isSaidBefore ?? true else { return false }
        return Self(first, otherForms: Array(forms.dropFirst()), check: check, remark: remark, onlyWhere: onlyWhere)
            .saidBefore(of: request) == self
    }
}

extension Structure {
    /// The answer with `["whole-number",1]` for each `Constant.wholeNumber`, and each
    /// solution that has one held to its not being 0 where it `isButZero`.
    fileprivate func numberingWholeNumbers(isButZero: Bool) -> Structure {
        guard holdsWholeNumber else { return self }
        let numbered = solutions.map { solution -> Structure in
            guard solution.holdsWholeNumber else { return solution }
            let numbered = solution.replacing(.constant(.wholeNumber), with: .firstWholeNumber)
            return isButZero ? .operation(.holding, [numbered, .firstIsNotZero]) : numbered
        }
        return numbered.count == 1 ? numbered[0] : .operation(.list, numbered)
    }

    /// The same undone, and what is said of the number, if there is one: `nil` for an
    /// answer that no app before the numbers could show.
    fileprivate var withWholeNumbersAsConstants: (structure: Structure, kind: EngineResult.Remark.Kind?)? {
        var kinds: Set<EngineResult.Remark.Kind> = []
        var found: [Structure] = []
        for solution in solutions {
            let (alone, statements) = solution.solution
            let plain = alone.replacing(.firstWholeNumber, with: .constant(.wholeNumber))
            guard statements.isEmpty || statements == [.firstIsNotZero], plain.isWhatOneEquationHas else { return nil }
            if plain != alone { kinds.insert(statements.isEmpty ? .anyWholeNumber : .anyWholeNumberButZero) }
            found.append(plain)
        }
        guard kinds.count <= 1 else { return nil }
        return (found.count == 1 ? found[0] : .operation(.list, found), kinds.first)
    }

    private static let firstWholeNumber = Structure.operation(.anyWhole, [.whole(WholeNumber(digits: "1")!)])
    private static let firstIsNotZero = Structure.operation(
        .notEqual, [firstWholeNumber, .whole(WholeNumber(digits: "0")!)])

    /// The structure with `new` in place of each `old`.
    private func replacing(_ old: Structure, with new: Structure) -> Structure {
        if self == old { return new }
        return switch self {
        case .whole, .decimal, .name, .constant: self
        case .operation(let head, let children): .operation(head, children.map { $0.replacing(old, with: new) })
        case .function(let name, let arguments): .function(name, arguments.map { $0.replacing(old, with: new) })
        case .matrix(let rows): .matrix(rows.map { $0.map { $0.replacing(old, with: new) } })
        }
    }

    /// Whether nothing is in it that an answer had none of before: a relation but one
    /// equation, a system, or a number of an answer.
    private var isWhatOneEquationHas: Bool {
        parts.allSatisfy { part in
            guard case .operation(let head, _) = part else { return true }
            return head.comparison == nil && head != .system && !Head.ofAnswers.contains(head)
        }
    }
}
