import EngineInterface
import ExpressionCore

/// Two lines, each `across`·x + `upward`·y = `total`, and where they cross by Cramer's rule
/// in whole numbers: what the engine's answer to them is held to, and the marks a graph
/// makes of that answer.
public struct LinePair: Sendable, CustomStringConvertible {
    private struct Line {
        let across: Int, upward: Int, total: Int

        var encoded: String { #"["eq",["add",["mul",\#(across),"x"],["mul",\#(upward),"y"]],\#(total)]"# }
    }

    /// How the two lie.
    public enum Meeting: Hashable, Sendable {
        /// The one place, each coordinate a fraction that is not in its lowest terms.
        case crossing(across: Fraction, upward: Fraction)
        /// They are one line.
        case endless
        case apart
    }

    public struct Fraction: Hashable, Sendable {
        let over: Int, under: Int

        public var value: Double { Double(over) / Double(under) }

        /// In its lowest terms, as the engine writes it.
        public var encoded: String {
            var (greatest, rest) = (abs(over), abs(under))
            while rest != 0 { (greatest, rest) = (rest, greatest % rest) }
            let (above, below) = (over * under.signum() / greatest, abs(under) / greatest)
            return below == 1 ? "\(above)" : #"["div",\#(above),\#(below)]"#
        }
    }

    private let one: Line, other: Line

    public var description: String { "\(one.encoded) and \(other.encoded)" }

    /// 240 of them, the same on every run: in every ten, two have one slope, of which one is
    /// the same line twice.
    public static let drawn: [LinePair] = {
        var random = SeededGenerator(seed: 613)
        func number(but zero: Bool = true) -> Int {
            let drawn = Int.random(in: -12...12, using: &random)
            return drawn == 0 && !zero ? 5 : drawn
        }
        return (0..<240).map { index in
            let one = Line(across: number(but: index % 10 > 1), upward: number(but: false), total: number())
            guard index % 10 < 2 else {
                return LinePair(
                    one: one, other: Line(across: number(but: false), upward: number(), total: number()))
            }
            let times = number(but: false)
            return LinePair(
                one: one,
                other: Line(
                    across: one.across * times, upward: one.upward * times, total: one.total * times + index % 10))
        }
    }()

    public var meeting: Meeting {
        let under = one.across * other.upward - other.across * one.upward
        let across = one.total * other.upward - other.total * one.upward
        let upward = one.across * other.total - other.across * one.total
        guard under == 0 else {
            return .crossing(across: .init(over: across, under: under), upward: .init(over: upward, under: under))
        }
        return across == 0 && upward == 0 ? .endless : .apart
    }

    /// What Solve asks of them.
    public var request: EngineRequest {
        get throws {
            let asked = #""expression":["system",\#(one.encoded),\#(other.encoded)],"arguments":[["list","x","y"]]"#
            return try EngineRequest(encoded: Array(#"{"version":6,"operation":"solve",\#(asked)}"#.utf8))
        }
    }
}
