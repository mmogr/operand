import Foundation
import Synchronization

/// Cancels calculations and times how long the engine takes to be free again:
/// from just before the cancel is sent to another request's answer, that
/// request being already in line and next to no work. Runs on a thread that
/// is neither the main one nor the engine's.
struct CancelTrial {
    /// One calculation and its cancel.
    struct Attempt: Encodable {
        let way: String
        let load: String
        /// Whether it ran on the thread that initialised the interpreter.
        let onEngine: Bool
        /// Whether an interrupt reached the calculation before it ended.
        let interrupted: Bool
        /// Whether `way` had not stopped it in two seconds, and another did.
        let rescued: Bool
        let seconds: Double
    }

    /// Twenty tries of the way chosen that each landed, and how many it took.
    struct Repeated: Encodable {
        let load: String
        let tries: Int
        let worst: Double
        let median: Double
        /// How many times it was answered rightly when asked again after a
        /// cancel, or nil for work that has no answer.
        let right: Int?
        /// Its time asked again straight after each cancel, the median and the
        /// longest, and its time with nothing cancelled and the caches emptied.
        let again: Double?
        let againLongest: Double?
        let uncancelled: Double
    }

    /// The slowest request left to finish, with the trace function in place
    /// and without.
    struct Cost: Encodable {
        let plain: Double
        let traced: Double
    }

    /// One cancel in the first request a process is given, and whether a
    /// request that needs the same tables was then answered rightly.
    struct FirstUse: Encodable {
        let firstUse: Bool
        let seconds: Double
        let right: Bool
        /// The time of the request that needs the same table, straight after
        /// the cancel, and asked once more after that.
        let after: Double
        let later: Double
    }

    /// One answer to a request asked for as any is, through Cancellable.
    private struct Answer: Decodable {
        let right: Bool
        let seconds: Double
    }

    private struct Load {
        let name: String
        let function: String
        var arguments: [Int] = []
    }

    private static let chosen = InterruptWay.signal
    private static let ways: [(way: InterruptWay, name: String)] = [
        (.signal, "PyErr_SetInterruptEx"), (.asyncException, "PyThreadState_SetAsyncExc"),
        (.pendingCall, "Py_AddPendingCall"), (.trace, "PyEval_SetTrace"),
    ]

    private let slowest: Load
    private let probe: Load
    private let other = EngineThread("Other")

    /// `probe` is a request whose answer a cancel can spoil.
    init(slowest: Int, probe: Int) {
        self.probe = Load(name: "an integral not of the 27", function: "work", arguments: [probe])
        self.slowest = Load(name: "the slowest request", function: "work", arguments: [slowest])
    }

    func run(_ report: (any Encodable) -> Void) throws(Interpreter.Failure) {
        let endless = Load(name: "an endless loop", function: "endless")
        let power = Load(name: "a huge whole-number power", function: "power")
        let plain = try median(of: .signal, slowest)
        for load in [slowest, endless, power, Load(name: "a loop inside C", function: "c_loop")] {
            for (way, _) in Self.ways {
                report(try attempt(way, load, after: load.name == slowest.name ? plain / 2 : 0.2))
            }
        }
        for way in [InterruptWay.signal, .asyncException] {
            report(try attempt(way, endless, after: 0.2, on: other))
        }
        report(Cost(plain: plain, traced: try median(of: .trace, slowest)))
        report(try repeated(slowest, lasting: plain))
        report(try repeated(power, lasting: 1))
        report(try repeated(probe, lasting: try median(of: .signal, probe)))
    }

    /// Cancels this process's first request, `slowest` here, and then asks for
    /// `probe`.
    func firstUse(after delay: Double) throws(Interpreter.Failure) -> FirstUse {
        let one = try attempt(Self.chosen, slowest, after: delay)
        let after = try ask(probe)
        let later = try ask(probe)
        return FirstUse(
            firstUse: one.interrupted, seconds: one.seconds, right: after.right && later.right,
            after: after.seconds, later: later.seconds)
    }

    /// `load` asked for as any request is.
    private func ask(_ load: Load) throws(Interpreter.Failure) -> Answer {
        let text = try onEngine { () throws(Interpreter.Failure) in
            try Cancellable(Self.chosen).run("right", load.arguments)
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: Data((text ?? "").utf8)) else {
            throw Interpreter.Failure(message: "no answer to \(load.name)")
        }
        return answer
    }

    /// Cancels `load` until twenty cancels have landed, each at another point
    /// of the time it takes. One that ends first is not counted.
    private func repeated(_ load: Load, lasting seconds: Double) throws(Interpreter.Failure) -> Repeated {
        var times: [Double] = []
        var tries = 0
        var right = 0
        var again: [Double] = []
        while times.count < 20 {
            guard tries < 100 else {
                throw Interpreter.Failure(message: "of 100 cancels, fewer than 20 landed before \(load.name) ended")
            }
            let point = (Double(tries % 20) + 0.5) / 20
            let one = try attempt(Self.chosen, load, after: seconds * point)
            tries += 1
            if one.rescued { throw Interpreter.Failure(message: "a cancel did not stop \(load.name)") }
            guard one.interrupted else { continue }
            times.append(one.seconds)
            if !load.arguments.isEmpty {
                let answer = try ask(load)
                right += answer.right ? 1 : 0
                again.append(answer.seconds)
            }
        }
        times.sort()
        again.sort()
        return Repeated(
            load: load.name, tries: tries, worst: times[19], median: (times[9] + times[10]) / 2,
            right: load.arguments.isEmpty ? nil : right, again: again.isEmpty ? nil : (again[9] + again[10]) / 2,
            againLongest: again.last, uncancelled: seconds)
    }

    private func attempt(
        _ way: InterruptWay, _ load: Load, after delay: Double, on thread: EngineThread = .shared
    ) throws(Interpreter.Failure) -> Attempt {
        let request = Cancellable(way)
        let started = DispatchSemaphore(value: 0)
        let free = DispatchSemaphore(value: 0)
        let outcome = Mutex<Result<String?, Interpreter.Failure>>(.success(nil))
        let next = Mutex<Result<String, Interpreter.Failure>>(.success(""))
        thread.submit {
            started.signal()
            let result = Result { () throws(Interpreter.Failure) in try request.run(load.function, load.arguments) }
            outcome.withLock { $0 = result }
        }
        started.wait()
        Thread.sleep(forTimeInterval: delay)

        let start = ContinuousClock.now
        let end = Mutex(start)
        thread.submit {
            let result = Result { () throws(Interpreter.Failure) in try Interpreter.trialText("count") }
            end.withLock { $0 = .now }
            next.withLock { $0 = result }
            free.signal()
        }
        let rescued = !request.cancel(for: 2)
        if rescued {
            // By a way that works on that thread, so that work which never
            // ends is stopped.
            _ = request.cancel(
                by: thread === EngineThread.shared && way != .signal ? .signal : .asyncException, for: 60)
        }
        free.wait()
        // A signal sent for another thread waits for the engine's.
        EngineThread.shared.submit {
            Interpreter.settle()
            free.signal()
        }
        free.wait()
        _ = try next.withLock { $0 }.get()
        return Attempt(
            way: Self.ways.first { $0.way == way }?.name ?? "", load: load.name,
            onEngine: thread === EngineThread.shared, interrupted: try outcome.withLock { $0 }.get() == nil,
            rescued: rescued, seconds: (end.withLock { $0 } - start) / .seconds(1))
    }

    /// A request's time when nothing cancels it, the median of five.
    private func median(of way: InterruptWay, _ load: Load) throws(Interpreter.Failure) -> Double {
        try onEngine { () throws(Interpreter.Failure) in
            var times: [Double] = []
            for _ in 0..<5 {
                let start = ContinuousClock.now
                _ = try Cancellable(way).run(load.function, load.arguments)
                times.append((ContinuousClock.now - start) / .seconds(1))
            }
            return times.sorted()[2]
        }
    }

    /// Runs `work` on the engine's thread and waits for it.
    private func onEngine<Success: Sendable>(
        _ work: @escaping @Sendable () throws(Interpreter.Failure) -> Success
    ) throws(Interpreter.Failure) -> Success {
        let done = DispatchSemaphore(value: 0)
        let found = Mutex<Result<Success, Interpreter.Failure>?>(nil)
        EngineThread.shared.submit {
            let result = Result(catching: work)
            found.withLock { $0 = result }
            done.signal()
        }
        done.wait()
        guard let result = found.withLock({ $0 }) else { throw Interpreter.Failure(message: "no result") }
        return try result.get()
    }
}
