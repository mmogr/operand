import EngineInterface
import ExpressionCore

/// Where the rows of a system cross: the solutions that Solve gives of it, and nothing that
/// is read off the curves. A solution is a point where it gives a number for x and one for y.
public struct Crossings: Hashable, Sendable {
    /// In the order the engine gives the solutions, each place once.
    public let points: [MarkedPoint]
    /// Why there is none, or why these are not every solution, if that is so.
    public let sentence: String?

    /// The names of the axes.
    public typealias Axes = (across: Name, upward: Name)

    /// Why a solution is no point. Of several the first is said.
    private enum Reason: CaseIterable {
        case hasNoEnd, turnsOnLetters, givesNoPlace, isNotReal, isNotPlaced, mayHaveOthers

        var words: String {
            switch self {
            case .hasNoEnd: Said.solutionsHaveNoEnd
            case .turnsOnLetters: Said.solutionsTurnOnLetters
            case .givesNoPlace: Said.solutionsWithoutAPlace
            case .isNotReal: Said.notEverySolutionIsReal
            case .isNotPlaced: Said.notEverySolutionIsPlaced
            case .mayHaveOthers: Said.mayBeOtherSolutions
            }
        }
    }

    /// None, for the reason `words` give.
    init(none words: String) {
        points = []
        sentence = Said.marking(none: true, words)
    }

    /// What `result`, the engine's to a system whose rows have the `curves`, gives over
    /// the `axes`.
    init(_ result: EngineResult, over axes: Axes, on curves: [RequestOwner]) {
        var points: [MarkedPoint] = []
        var reasons: Set<Reason> = result.isWhole ? [] : [.mayHaveOthers]
        var said: Sentence?
        for one in result.cases {
            switch one.content {
            case _ where one.condition != nil: reasons.insert(.turnsOnLetters)
            case .sentence(let sentence): said = sentence
            case .forms(let forms, let check, let remark):
                if remark.kinds.contains(.othersLeftOut) { reasons.insert(.mayHaveOthers) }
                // The first form, and the one with its numbers as decimals where there is one.
                let solutions = forms.first?.solutions ?? []
                let turned = forms.dropFirst().first?.solutions ?? []
                for (solution, decimals) in zip(solutions, turned.count == solutions.count ? turned : solutions) {
                    guard let across = solution.value(of: axes.across), let upward = solution.value(of: axes.upward)
                    else {
                        reasons.insert(solution.hasNoEnd ? .hasNoEnd : .givesNoPlace)
                        continue
                    }
                    let coordinates = [
                        EngineResult(across, rounded: decimals.value(of: axes.across), check),
                        EngineResult(upward, rounded: decimals.value(of: axes.upward), check),
                    ]
                    guard let place = coordinates[0].value, let height = coordinates[1].value else {
                        reasons.insert(solution.hasNoEnd ? .hasNoEnd : Self.reason(for: [across, upward]))
                        continue
                    }
                    let point = MarkedPoint(
                        across: coordinates[0], height: coordinates[1], on: curves,
                        at: Curve.Point(across: place, height: height))
                    if !points.contains(point) { points.append(point) }
                }
            }
        }
        self.points = points
        if let said {
            let isAll = said == .noSolution || said == .noRealSolution
            sentence = isAll ? said.text : Said.marking(none: true, said.text)
        } else {
            sentence = Reason.allCases.first(where: reasons.contains).map { reason in
                // One that is not real is no crossing, so none is missing.
                let isMissing = points.isEmpty || reason != .isNotReal && reason != .mayHaveOthers
                return isMissing ? Said.marking(none: points.isEmpty, reason.words) : reason.words
            }
        }
    }

    private static func reason(for values: [Structure]) -> Reason {
        func areHeld(_ isOne: (Structure) -> Bool) -> Bool { values.contains { $0.holds(isOne) } }
        if areHeld({ if case .name = $0 { true } else { false } }) { return .turnsOnLetters }
        return areHeld { $0 == .constant(.imaginaryUnit) } ? .isNotReal : .isNotPlaced
    }
}

extension Solution {
    fileprivate func value(of name: Name) -> Structure? {
        parts.lazy.compactMap { part in
            if case .operation(.equation, let sides) = part, sides[0] == .name(name) { sides[1] } else { nil }
        }.first
    }

    /// Whether a number of it is free, or any whole one, and it is real. Of a family with i
    /// in it no curve has a point that another solution does not give.
    fileprivate var hasNoEnd: Bool {
        !parts.contains { $0.holds { $0 == .constant(.imaginaryUnit) } }
            && parts.contains { part in
                part.holds {
                    if case .operation(let head, _) = $0 { [.free, .anyWhole].contains(head) } else { false }
                }
            }
    }
}

extension EngineResult {
    /// A coordinate: `value` as it is given, exact or a decimal, and as a decimal after it
    /// where it has another.
    fileprivate init(_ value: Structure, rounded: Structure?, _ check: Check) {
        let isDecimal = if case .decimal = value { true } else { false }
        let other = rounded.flatMap { $0 == value ? nil : Form($0, isApproximate: true) }
        self.init(Form(value, isApproximate: isDecimal), otherForms: [other].compactMap(\.self), check: check)
    }
}

extension EngineQueue {
    /// How long the engine may take over a system before the curves of the graph are drawn,
    /// and after. Both are choices.
    static let limitBeforeCurves = Duration.seconds(1)
    static let limitAfterCurves = MarkedPoints.limit

    /// The crossings of a system, whose solutions over the `axes` `request` asks
    /// for as Solve does, and whose rows have the `curves`. It is asked for as `owner`, no
    /// curve's: a later call for it supersedes this one.
    ///
    /// Most are had before the curves are drawn, so that the graph opens on them. One that
    /// takes long is asked for again once the curves are, and holds none of them up. It is
    /// `nil` if it was given up to let lines in, and is then to be asked for again.
    public func crossings(
        _ request: EngineRequest, over axes: Crossings.Axes, on curves: [RequestOwner],
        as owner: RequestOwner, clock: any Clock<Duration>
    ) async -> Crossings? {
        let window = window(for: owner, to: .marking)
        do throws(EngineError) {
            for (isSlow, limit) in [(false, Self.limitBeforeCurves), (true, Self.limitAfterCurves)] {
                switch try await result(of: request, in: window, isSlow: isSlow, within: limit, on: clock) {
                case .found(let result): return Crossings(result, over: axes, on: curves)
                case .interrupted: return nil
                case .outOfTime: continue
                }
            }
            return Crossings(none: Said.longToSolve)
        } catch .failed(let sentence) {
            return Crossings(none: sentence.text)
        } catch {
            return nil
        }
    }
}
