import EngineInterface
import ExpressionCore

/// What a line shows while it waits to be worked out (docs/spec.md, Speed).
///
/// A line that has waited `delay` for one request shows a mark that cancels
/// it; one answered sooner never shows it. The mark is the same whichever of
/// these it waits for, and VoiceOver says which. A line the native arithmetic
/// works out never waits for the engine, so it never says the engine is loading.
public enum LineProgress: Hashable, Sendable {
    /// The line waits for the engine, which is still loading.
    case loading
    /// The line has waited `delay` or longer for the request it waits for.
    case working

    /// How long a line waits for one request before it shows that it
    /// waits. Whoever holds the worksheet measures it on a clock it is
    /// given, and tells `Overdue` once it has passed.
    public static let delay: Duration = .milliseconds(300)

    /// How long the engine loads before the screen says so in words.
    public static let longLoad: Duration = .seconds(5)

    /// What the line waits for, as VoiceOver says it.
    public var sentence: String {
        switch self {
        case .loading: Said.loading
        case .working: Said.working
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
    /// when it does not wait, or has waited less than the delay.
    public func progress(of line: Line, engine: EngineState) -> LineProgress? {
        guard case .waiting(let request) = line.state, lines[line.id] == request else { return nil }
        return engine == .loading && (line.origin != nil || !request.isNative) ? .loading : .working
    }
}
