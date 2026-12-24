import XCTest

/// A worksheet to open the app on. A key tapped takes a test 0.4 s on a fast
/// Mac and seconds on a slow one, so the lines a test is not about are opened
/// and not typed.
struct SavedLines {
    /// In the third version of the saved form, the first with curves, which every
    /// later one opens.
    let text: String

    /// The lines of each section, in order, each written with digits, `-`, `*`
    /// for ×, `:` for := and names of one letter. The last of them all is the
    /// edited line. With `plotted` each has its curve.
    init(_ sections: [[String]], plotted: Bool = false) {
        var (last, curves) = (0, 0)
        func identity() -> Int {
            last += 1
            return last
        }
        let saved = sections.map { lines in
            let section = identity()
            let saved = lines.map { line in
                defer { curves += 1 }
                let plot = plotted ? #","plot":\#(curves)"# : ""
                return #"{"id":\#(identity()),"tree":{"version":1,"root":[\#(Self.root(of: line))]}\#(plot)}"#
            }
            return #"{"id":\#(section),"title":"","lines":[\#(saved.joined(separator: ","))]}"#
        }
        text = #"{"version":3,"next":\#(last + 1),"sections":[\#(saved.joined(separator: ","))]}"#
    }

    private static func root(of line: String) -> String {
        line.enumerated().map { place, character in
            let kind =
                switch character {
                case "0"..."9": #""digit","digit":\#(character)"#
                case "-": #""minus""#
                case "*": #""times""#
                case ":": #""defines""#
                default: #""name","name":"\#(character)""#
                }
            return #"{"id":\#(place + 1),"kind":\#(kind)}"#
        }.joined(separator: ",")
    }

    /// Saves them in `folder`, as the app does.
    func save(in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appending(path: "Worksheet.json"))
    }
}
