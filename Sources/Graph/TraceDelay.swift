/// Why the height at a traced point has been blank for a while. The words are
/// the same however many numbers the finger has passed since.
enum TraceDelay {
    /// A line of the worksheet is being worked out, and goes first.
    case line
    /// The engine has the question, or is about to.
    case engine

    /// How long no height is said before the wait is. It is a choice.
    static let limit = Duration.seconds(1)

    var text: String {
        switch self {
        case .line: "Waiting for a line to finish"
        case .engine: "Still working it out"
        }
    }

    /// As it follows the number along the axis.
    var spoken: String {
        switch self {
        case .line: "waiting for a line to finish"
        case .engine: "still working it out"
        }
    }
}
