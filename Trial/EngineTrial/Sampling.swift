import Foundation

/// The time for the engine to sample 1,000 points of sin(a·x) and hand them
/// to Swift, as the median of ten values of `a` after one that is not timed.
/// `compiled` calls the function SymPy writes once for the tree; `evaluated`
/// has SymPy evaluate the tree itself at each point. `error` is the furthest
/// any point is from Swift's own sine.
struct Sampling: Encodable {
    let compiled: Double
    let evaluated: Double
    let error: Double

    static func read() throws(Interpreter.Failure) -> Sampling {
        var error = 0.0
        let compiled = try median(compiled: true, error: &error)
        let evaluated = try median(compiled: false, error: &error)
        return Sampling(compiled: compiled, evaluated: evaluated, error: error)
    }

    private static func median(compiled: Bool, error: inout Double) throws(Interpreter.Failure) -> Double {
        var times: [Double] = []
        for step in 0...10 {
            let start = ContinuousClock.now
            let points = try Interpreter.trialDoubles("sample", [step, compiled ? 1 : 0])
            let time = (ContinuousClock.now - start) / .seconds(1)
            if step > 0 { times.append(time) }
            guard points.count == 1_000 else { throw Interpreter.Failure(message: "\(points.count) points, not 1,000") }
            for (index, value) in points.enumerated() {
                let place = -10 + 20 * Double(index) / 999
                error = max(error, abs(value - sin((1 + Double(step) / 10) * place)))
            }
        }
        times.sort()
        return (times[4] + times[5]) / 2
    }
}
