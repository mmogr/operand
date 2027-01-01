import XCTest

/// The row of a line that has a result: the innermost element that holds the line's
/// expression and a result.
struct Row: CustomStringConvertible {
    /// What the line reads.
    let reads: String
    let frame: CGRect

    /// Where its top is and how tall it is, in points.
    var description: String { String(format: "%@ at %.1f, %.1f tall", reads, frame.minY, frame.height) }
}

/// What the app says at one time of an element: the rows in it, and where what it
/// scrolls is.
struct Rows: CustomStringConvertible {
    private(set) var all: [Row] = []
    /// What the outermost list in it scrolls, whose top is higher the further down the
    /// list is.
    private var scrolled: CGRect?
    private var lines: [String] = []
    private var hasResult = false

    /// An element with more than one line in it is no line's row: where a line says
    /// something in place of a result, the innermost that holds it and a result is the
    /// stack of all the lines.
    @MainActor init(in element: any XCUIElementSnapshot) {
        for part in element.children.map(Rows.init) {
            all += part.all
            lines += part.lines
            hasResult = hasResult || part.hasResult
            scrolled = scrolled ?? part.scrolled
        }
        if element.elementType == .scrollView {
            scrolled = element.children.map(\.frame).max { $0.height < $1.height }
        }
        if element.label == "Expression", let reads = element.value as? String { lines.append(reads) }
        hasResult = hasResult || element.label == "Result"
        if all.isEmpty, hasResult, lines.count == 1 { all = [Row(reads: lines[0], frame: element.frame)] }
    }

    /// Where the row of the line that reads `value` is.
    func frame(of value: String) -> CGRect? { all.last { $0.reads == value }?.frame }

    var description: String {
        let list = scrolled.map { String(format: "the lines from %.1f, %.1f tall", $0.minY, $0.height) }
        return ([list ?? "no list"] + all.map(\.description)).joined(separator: "; ")
    }
}
