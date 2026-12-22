import EngineInterface

/// What a line shows while it waits to be worked out (docs/spec.md, Speed).
///
/// A line that has waited `delay` for one request shows that it is working,
/// with Cancel; one answered sooner never shows it. A line that waits for
/// the engine while the engine is still loading says so at once, with
/// Cancel. A line the native arithmetic works out never waits for the
/// engine, so it never says the engine is loading.
public enum LineProgress: Hashable, Sendable {
    /// The line waits for the engine, which is still loading.
    case loading
    /// The line has waited `delay` or longer for the request it waits for.
    case working

    /// How long a line waits for one request before it shows that it is
    /// working. Whoever holds the worksheet measures it on a clock it is
    /// given, and tells `Overdue` once it has passed.
    public static let delay: Duration = .milliseconds(300)

    /// What the line says, or `nil` for the working mark alone.
    public var sentence: String? {
        switch self {
        case .loading: "The engine is loading."
        case .working: nil
        }
    }
}

/// The lines that have waited `LineProgress.delay` or longer, each for the
/// request it waited for then: a line that asks something else, or is
/// answered, is let go, so it shows nothing until it has waited the delay
/// again.
public struct Overdue: Hashable, Sendable {
    private var lines: [LineID: EngineRequest] = [:]

    public init() {}

    /// Notes that the line `id` has waited `LineProgress.delay` for `request`,
    /// if it still waits for it in `worksheet`.
    public mutating func passed(_ id: LineID, _ request: EngineRequest, in worksheet: Worksheet) {
        guard worksheet.line(id)?.state == .waiting(request) else { return }
        lines[id] = request
    }

    /// Lets go of each line that no longer waits, in `worksheet`, for the
    /// request it was noted for.
    public mutating func follow(_ worksheet: Worksheet) {
        lines = lines.filter { id, request in worksheet.line(id)?.state == .waiting(request) }
    }

    /// What `line` shows while it waits, with the engine in `engine`; `nil`
    /// when it does not wait, or has waited less than the delay for an
    /// engine that has loaded or that the line does not need.
    public func progress(of line: Line, engine: EngineState) -> LineProgress? {
        guard case .waiting(let request) = line.state else { return nil }
        if engine == .loading, line.origin != nil || !request.isNative { return .loading }
        return lines[line.id] == request ? .working : nil
    }
}
