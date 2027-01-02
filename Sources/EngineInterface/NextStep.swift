import ExpressionCore
import Operations

/// What is said of a request the engine has no result for: why, and what can be
/// done next where there is something. What that is depends on what was asked:
/// a decimal is worked out from numbers for a limit, a sum, a product or an
/// integral between two ends, and for no derivative, and only an equation of one
/// name has two sides to plot.
extension EngineRequest {
    /// What is said in place of a result where the engine names `sentence`.
    public func sentence(after sentence: Sentence) -> String {
        switch sentence {
        case .argumentsDoNotFit: return unfit
        case .cannotSolve: return Said.cannotSolve + stepToSolve
        case .noAntiderivative, .couldNotDoThis:
            if operation == .approximate { return Said.noDecimal }
            return stepToADecimal(after: sentence)
        case .tooLarge where operation != .approximate && mayHaveADecimal && expression.freeNames.isEmpty:
            return stepToADecimal(after: sentence)
        case .limitDoesNotExist:
            guard case .operation(.limit, let parts) = expression, parts.last?.isInfinite == false else {
                return sentence.text
            }
            return "\(sentence.text) \(Said.tryASide)"
        default: return sentence.text
        }
    }

    /// What the operation takes, which it was not given.
    private var unfit: String {
        switch operation {
        case .solve: Said.onlyAnEquation
        case .determinant, .inverse, .transpose, .eigenvalues, .rowReduce: Said.needsAMatrix
        default: Said.doesNotFit
        }
    }

    /// After an equation that was not solved. One with i in it has no side to plot, and of a
    /// system, or of several unknowns, nothing is known to help.
    private var stepToSolve: String {
        if case .operation(.system, _) = expression { return "" }
        guard unknowns?.names.count == 1 else { return "" }
        let names = expression.freeNames
        guard arguments.first == names.first.map(Structure.name), names.count == 1 else {
            return names.count > 1 ? " \(Said.tryNumbers)" : ""
        }
        return expression.holds { $0 == .constant(.imaginaryUnit) } ? "" : " \(Said.tryThePlot)"
    }

    /// Whether all that can have been left undone in it is of a kind that has a
    /// decimal worked out from numbers.
    private var mayHaveADecimal: Bool {
        expression.holds { part in
            switch part.head {
            case .sum, .product, .limit, .limitFromLeft, .limitFromRight, .integral: true
            default: false
            }
        }
            && !expression.holds { part in
                switch part {
                case .matrix, .operation(.derivative, _): true
                case .operation(.integral, _): !part.isBetweenTwoEnds
                default: false
                }
            }
    }

    /// What is said where no value was found, and how a decimal may be.
    private func stepToADecimal(after sentence: Sentence) -> String {
        if mayHaveADecimal {
            return expression.freeNames.isEmpty
                ? "\(Said.noExactValue) \(Said.tryADecimal)" : "\(sentence.text) \(Said.tryNumbersForADecimal)"
        }
        let isIndefinite =
            if case .operation(.integral, _) = expression { !expression.isBetweenTwoEnds } else {
                operation == .integrate
            }
        guard sentence == .noAntiderivative, isIndefinite, expression.freeNames.count == 1 else { return sentence.text }
        return "\(sentence.text) \(Said.tryBothEnds)"
    }
}

extension Structure {
    fileprivate var head: Head? { if case .operation(let head, _) = self { head } else { nil } }

    /// Whether it is an integral from one end to another.
    fileprivate var isBetweenTwoEnds: Bool {
        if case .operation(.integral, let parts) = self { parts.count == 4 } else { false }
    }

    /// Whether it, or a part of it, `isOne`.
    fileprivate func holds(_ isOne: (Structure) -> Bool) -> Bool {
        var pending = [self]
        while let part = pending.popLast() {
            if isOne(part) { return true }
            switch part {
            case .operation(_, let parts), .function(_, let parts): pending += parts
            case .matrix(let rows): pending += rows.joined()
            case .whole, .decimal, .name, .constant: break
            }
        }
        return false
    }
}
