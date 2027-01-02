import ExpressionCore

/// What an answer may be. A reply that is none is refused whole (`EngineCases.swift`),
/// here by what it is made of and then against what was asked.
///
/// Of the ways to say one thing that are told apart by how they are written, one is
/// taken. No solution is in a list twice, nor a place in two cases. What is to hold, of
/// the letters or of a solution's numbers, is in one order, each once
/// (`ConditionOrder.swift`): a number alone is on the right of a relation, two bounds
/// of one thing are a chain, and no end is at infinity. What takes working out is not
/// told: that 2a > 0 is a > 0, that b < a is a > b, that two cases or two solutions
/// share a value, or which of them is first.
///
/// A `list` is of solutions of which any may be the one, so it means "or"; a
/// `system` is of what holds at once, and means "and". A solution is
///
///     ["eq","x",V]                          one unknown, V with none of them in it
///     ["lt",["le",V,"x"],V]  ["gt","x",V]   a stretch of its values, from the least up,
///                                           or with the unknown first
///     ["system",["eq","x",V],["eq","y",V]]  two unknowns or more, in the order asked for
///     ["where",S,["le",["free",1],3],...]   one of those, S, and what its numbers are held to
///
/// The numbers an answer leaves free, `["free",1]`, and any whole number,
/// `["whole-number",1]`, stand in its solutions alone. Each solution counts its own
/// from 1, each of the two kinds apart, in the order they are first used.
extension EngineResult {
    /// The most cases there are.
    public static let maximumCases = 32

    /// The result of these cases, or `nil` unless they are an answer, said as it is to be.
    public init?(cases: [Case], isWhole: Bool = true) {
        let conditions = cases.compactMap(\.condition)
        guard (1...Self.maximumCases).contains(cases.count), cases.allSatisfy(\.hasTheShapeOfOne),
            // One that holds always is the only one.
            conditions.count == cases.count || cases.count == 1,
            // No two are of one place, which is written in one order.
            Set(conditions).count == conditions.count,
            // One place is never all there is, and an answer for only some values leaves out the rest.
            !isWhole || conditions.count != 1 && conditions.allSatisfy(\.some.isEmpty)
        else { return nil }
        self.init(unchecked: cases, isWhole: isWhole)
    }

    /// Whether it answers `request`: Solve's solutions give the unknowns it asked
    /// for and nothing else, and no other operation says how many there are.
    public func answers(_ request: EngineRequest) -> Bool {
        let unknowns = request.unknowns
        let asked = Set(unknowns?.names ?? [])
        let held = Set((request.arguments.flatMap(\.freeNames) + request.expression.freeNames)).subtracting(asked)
        return cases.allSatisfy { answer in
            guard Set(answer.condition?.names ?? []).isSubset(of: held) else { return false }
            switch answer.content {
            case .sentence(let sentence):
                // A matrix is no number: where each is a solution, it is one with free numbers.
                if case .matrix = unknowns, sentence == .everyNumber { return false }
                // Of anything else it is a failure, but where it is of some values alone.
                return unknowns != nil || sentence == .notDefined && answer.condition != nil
            case .forms(let forms, _, let remark):
                guard let unknowns else { return !forms.contains(where: \.expression.isASolutionAlone) }
                // A solution that is none at some values of the letters is not all there is.
                guard !remark.isOfSomeValues || request.letters.isEmpty || !isWhole else { return false }
                return forms.allSatisfy { $0.expression.solutions.allSatisfy { $0.solves(unknowns) } }
            }
        }
    }

    /// Whether it may be the other forms of a result: of one case, which holds always, with
    /// nothing said beside it.
    var isOtherForms: Bool {
        guard cases.count == 1, isWhole, case .forms(_, _, let remark) = cases[0].content else { return false }
        return remark.isEmpty
    }
}

extension EngineResult.Remark {
    /// Whether it says of a solution that it is none at some values of the letters.
    var isOfSomeValues: Bool { !kinds.isDisjoint(with: [.notWhereItDividesByZero, .notWhereARootIsNegative]) }

    /// Whether a case may say it: a family's whole number says itself what it is.
    var isOfACase: Bool { kinds.isDisjoint(with: [.anyWholeNumber, .anyWholeNumberButZero]) }
}

extension EngineResult.Case {
    fileprivate var hasTheShapeOfOne: Bool {
        switch content {
        case .sentence(let sentence): Self.sentences.contains(sentence)
        case .forms(let forms, _, let remark):
            !forms.isEmpty && remark.isOfACase && forms.allSatisfy(\.expression.hasTheShapeOfAnAnswer)
        }
    }
}

/// An unknown a solution gives, and its value, or the ends of the stretch it is in.
private struct Solved {
    let name: Name
    let values: [Structure]
    let isEqual: Bool
}

extension Structure {
    /// The solutions of an answer: the items of a list, or itself.
    var solutions: [Structure] {
        if case .operation(.list, let items) = self { items } else { [self] }
    }

    /// Whether only an answer to Solve may be this: it holds a number left free, or
    /// unknowns that hold together.
    fileprivate var isASolutionAlone: Bool {
        parts.contains { part in
            guard case .operation(let head, _) = part else { return false }
            return head == .system || Head.ofAnswers.contains(head)
        }
    }

    /// Whether it may be a form of an answer, whatever was asked.
    fileprivate var hasTheShapeOfAnAnswer: Bool {
        !holdsWholeNumber && (!isASolutionAlone || solutions.allSatisfy(\.isASolution)) && withEachSolutionOnce == self
    }

    /// The answer with no solution in it twice. What is no solution stays, as an eigenvalue
    /// that is one twice over.
    var withEachSolutionOnce: Structure {
        guard case .operation(.list, let items) = self else { return self }
        var seen: Set<Structure> = []
        let found = items.filter { seen.insert($0).inserted || !$0.isASolution }
        return found.count == 1 ? found[0] : .operation(.list, found)
    }

    /// The solution without what its numbers are held to, and that.
    var solution: (alone: Structure, statements: [Structure]) {
        if case .operation(.holding, let parts) = self { (parts[0], Array(parts.dropFirst())) } else { (self, []) }
    }

    /// Whether it is a solution of some unknowns, its numbers counted from 1 and held
    /// only to what is said of one that is in it.
    fileprivate var isASolution: Bool {
        let (alone, statements) = solution
        guard alone.unknownsSolved != nil, let numbers = alone.numbersInOrder else { return false }
        let said = statements.compactMap { EngineResult.Condition.Statement($0, ofNumbers: true) }
        return said.count == statements.count && said.count <= EngineResult.Condition.maximumStatements
            && EngineResult.Condition.inOrder(said) == said
            // A number equal to something is written as that in the solution.
            && said.allSatisfy { $0.relations != [.equal] }
            && said.flatMap(\.bounds).allSatisfy { bound in
                let held = bound.sides.flatMap(\.numbers)
                return !held.isEmpty && Set(held).isSubset(of: numbers)
            }
    }

    /// Whether it is a solution of `unknowns`, in their order.
    fileprivate func solves(_ unknowns: Unknowns) -> Bool {
        let (alone, statements) = solution
        guard isASolution, let solved = alone.unknownsSolved, solved.map(\.name) == unknowns.names else { return false }
        let values = solved.flatMap(\.values)
        guard values.allSatisfy({ Set($0.freeNames).isDisjoint(with: unknowns.names) }) else { return false }
        if case .matrix(_, let rows, let columns) = unknowns {
            guard case .matrix(let cells) = values[0], solved[0].isEqual else { return false }
            return cells.count == rows && cells[0].count == columns
        }
        // Where every unknown is any number at all, that is said by a sentence, and where
        // one alone is held to something, by its stretches.
        guard
            !solved.allSatisfy(\.isEqual) || !values.allSatisfy(\.isAFreeNumber) || Set(values).count < values.count
                || !statements.isEmpty && values.count > 1
        else { return false }
        return !values.contains { if case .matrix = $0 { true } else { false } }
    }

    /// Each unknown a solution gives, each once, and its value, or the ends of the
    /// stretch it is in; `nil` for what is no solution.
    private var unknownsSolved: [Solved]? {
        if case .operation(.system, let items) = self {
            let solved = items.compactMap { item in
                if case .operation(.equation, _) = item { item.unknownsSolved?.first } else { nil }
            }
            return solved.count == items.count && Set(solved.map(\.name)).count == items.count ? solved : nil
        }
        if case .operation(.equation, let sides) = self {
            guard case .name(let name) = sides[0] else { return nil }
            guard case .matrix(let rows) = sides[1] else {
                return sides[1].isAValue(withNumbers: true)
                    ? [Solved(name: name, values: [sides[1]], isEqual: true)] : nil
            }
            return rows.joined().allSatisfy { $0.isAValue(withNumbers: true) }
                ? [Solved(name: name, values: [sides[1]], isEqual: true)] : nil
        }
        guard let said = EngineResult.Condition.Statement(self, ofNumbers: true), said.relations != [.notEqual] else {
            return nil
        }
        // The unknown is first, or between the two ends.
        let place = said.sides.count == 3 ? 1 : 0
        guard case .name(let name) = said.sides[place] else { return nil }
        return [
            Solved(name: name, values: said.sides.indices.filter { $0 != place }.map { said.sides[$0] }, isEqual: false)
        ]
    }

    private var isAFreeNumber: Bool { if case .operation(.free, _) = self { true } else { false } }

    /// The free and whole numbers in it, or `nil` unless each kind is counted from 1 in
    /// the order they are first used.
    private var numbersInOrder: Set<Structure>? {
        var (seen, last) = (Set<Structure>(), [Head.free: 0, .anyWhole: 0])
        for number in numbers where seen.insert(number).inserted {
            guard case .operation(let head, let index) = number, let before = last[head],
                index[0].count(to: before + 1) == before + 1
            else { return nil }
            last[head] = before + 1
        }
        return seen
    }

    /// The free and whole numbers in it, in the order they are written.
    var numbers: [Structure] {
        parts.filter { if case .operation(.free, _) = $0 { true } else { $0.isAnyWhole } }
    }

    private var isAnyWhole: Bool { if case .operation(.anyWhole, _) = self { true } else { false } }

    /// Whether it is an expression alone: no relation, definition, list, tuple, system
    /// or matrix is in it, and no free or whole number but `withNumbers`, each then with
    /// its number.
    func isAValue(withNumbers: Bool) -> Bool {
        parts.allSatisfy { part in
            switch part {
            case .matrix, .constant(.wholeNumber): false
            case .operation(.free, let index), .operation(.anyWhole, let index):
                withNumbers && index[0].count(to: Self.maximumNodes) != nil
            case .operation(let head, _):
                head.comparison == nil
                    && ![.equation, .define, .list, .tuple, .system, .matrixOf, .holding, .notEqual].contains(head)
            // A number left free that is none, as `["free","k"]`, and not a function.
            case .function(let name, let arguments):
                !(withNumbers && name.text == Head.free.rawValue && arguments.count == 1)
            case .whole, .decimal, .name, .constant: true
            }
        }
    }

    /// The structures in it, itself first, each before those it holds and in the
    /// order they are written, walked with a list of its own.
    var parts: [Structure] {
        var (parts, pending) = ([Structure](), [self])
        while let part = pending.popLast() {
            parts.append(part)
            switch part {
            case .whole, .decimal, .name, .constant: break
            case .operation(_, let children), .function(_, let children): pending += children.reversed()
            case .matrix(let rows): pending += rows.joined().reversed()
            }
        }
        return parts
    }
}
