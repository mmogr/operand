import ExpressionCore

/// The decimals of an answer that `EngineResult.forms` has no way to say, as one of
/// several cases or unknowns. All of them turn together, so its numbers are asked for in
/// one request (`FormsRequest`), as a list of solutions of one name, whichever unknown,
/// case or end of a stretch each is of; and each case is given a second form with
/// what comes back in place of them. A value with a letter in it, or with a number the
/// answer leaves free, stays as it is, as it does in an answer of one case.
extension EngineResult {
    /// What is asked for them, or `nil` where the answer has such forms already, holds no
    /// number to ask of, or has one case that `forms` says.
    public var decimalsToAsk: FormsRequest? {
        let numbers = numbersToAsk
        guard forms.isEmpty, !numbers.isEmpty else { return nil }
        let asked = numbers.map { Structure.operation(.equation, [.name(Self.anyUnknown), $0]) }
        return FormsRequest(asked.count == 1 ? asked[0] : .operation(.list, asked))
    }

    /// The answer with a second form for each case that `found`, the reply to
    /// `decimalsToAsk`, has a decimal in; itself where it has none, and `nil` for a reply
    /// to anything else.
    func takingDecimals(of found: Self) -> Self? {
        guard let asked = decimalsToAsk?.expression, found.cases.count == 1,
            case .forms(let forms, _, _) = found.cases[0].content, forms.first?.expression == asked
        else { return nil }
        guard forms.count > 1 else { return self }
        let given = forms[1].expression.solutions.compactMap(\.valueOfAnEquation)
        let numbers = numbersToAsk
        guard given.count == numbers.count else { return nil }
        let decimals = Dictionary(uniqueKeysWithValues: zip(numbers, given))
        return Self(
            unchecked: cases.map { one in
                guard case .forms(let forms, let check, let remark) = one.content, !remark.leads,
                    let first = forms.first, !first.isApproximate
                else { return one }
                let turned = first.expression.mappingValues { decimals[$0] ?? $0 }
                guard turned != first.expression else { return one }
                let form = Form(turned, isApproximate: turned.holdsADecimal)
                return Case(.forms(forms + [form], check, remark), where: one.condition)
            }, isWhole: isWhole)
    }

    /// The name the numbers are asked of. It is in no answer, as the reply is taken apart.
    private static let anyUnknown = Name("x")!

    /// Each number in the cases whose one form is exact, once, in the order they are
    /// written; none where a case has another form. What `x/x = 1` leaves out is that
    /// number alone, and not one near it.
    private var numbersToAsk: [Structure] {
        var (numbers, seen) = ([Structure](), Set<Structure>())
        for one in cases {
            guard case .forms(let forms, _, let remark) = one.content else { continue }
            guard forms.count == 1 else { return [] }
            guard !forms[0].isApproximate, !remark.leads else { continue }
            _ = forms[0].expression.mappingValues { value in
                if value.isANumberToRound, seen.insert(value).inserted { numbers.append(value) }
                return value
            }
        }
        return numbers
    }
}

extension Structure {
    /// The answer with `change` of each value in it: what an unknown is equal to, each end
    /// of a stretch, each entry of a matrix, or an answer that is of no unknown. What its
    /// numbers are held to is left.
    fileprivate func mappingValues(_ change: (Structure) -> Structure) -> Structure {
        switch self {
        case .operation(.holding, let parts):
            return .operation(.holding, [parts[0].mappingValues(change)] + parts.dropFirst())
        case .operation(let head, let parts)
        where [.list, .system, .equation].contains(head) || head.comparison != nil:
            return .operation(head, parts.map { $0.mappingValues(change) })
        case .matrix(let rows): return .matrix(rows.map { $0.map(change) })
        default: return change(self)
        }
    }

    /// Whether it is a number that may have a decimal: no letter, and no number of the
    /// answer's, is in it, and it is no whole number.
    fileprivate var isANumberToRound: Bool {
        if case .whole = self { return false }
        return isAValue(withNumbers: false) && freeNames.isEmpty && !holdsADecimal
    }

    fileprivate var valueOfAnEquation: Structure? {
        if case .operation(.equation, let sides) = self { sides[1] } else { nil }
    }

    fileprivate var holdsADecimal: Bool { parts.contains { if case .decimal = $0 { true } else { false } } }
}
