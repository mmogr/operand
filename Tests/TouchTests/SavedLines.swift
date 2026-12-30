import XCTest

/// A worksheet to open the app on. A key tapped takes a test 0.4 s on a fast
/// Mac and seconds on a slow one, so the lines a test is not about are opened
/// and not typed.
struct SavedLines {
    /// In the sixth version of the saved form, the first with an inequality, which
    /// every later one opens.
    let text: String

    /// The lines of each section, in order, each written with digits, `-`, `+`,
    /// `=`, `<`, `*` for ×, `:` for :=, names of one letter, `/` for one over
    /// the rest and `^` for the power of a number, which can have decimals, or of a
    /// name to a whole number, and `(x)` for brackets around one digit or name.
    /// The last of them all is the edited line. With `plotted` each has its curve,
    /// and otherwise each of `plotting` has.
    init(_ sections: [[String]], plotted: Bool = false, plotting: Set<String> = []) {
        var (last, curves) = (0, 0)
        func identity() -> Int {
            last += 1
            return last
        }
        let saved = sections.map { lines in
            let section = identity()
            let saved = lines.map { line in
                let isPlotted = plotted || plotting.contains(line)
                defer { if isPlotted { curves += 1 } }
                let plot = isPlotted ? #","plot":\#(curves)"# : ""
                return #"{"id":\#(identity()),"tree":{"version":1,"root":[\#(Self.root(of: line))]}\#(plot)}"#
            }
            return #"{"id":\#(section),"title":"","lines":[\#(saved.joined(separator: ","))]}"#
        }
        text = #"{"version":6,"next":\#(last + 1),"sections":[\#(saved.joined(separator: ","))]}"#
    }

    private static func root(of line: some StringProtocol, from first: Int = 1) -> String {
        guard let character = line.first else { return "" }
        let line = String(line)
        if let power = line.prefixMatch(of: /([0-9.]+|[a-z])\^([0-9]+)/) {
            let (base, exponent) = (power.1, power.2)
            let slots = [("base", base, first + 1), ("exponent", exponent, first + 1 + base.count)]
                .map { #""\#($0)":[\#(root(of: $1, from: $2))]"# }.joined(separator: ",")
            let node = #"{"id":\#(first),"kind":"power",\#(slots)}"#
            let rest = line[power.range.upperBound...]
            return rest.isEmpty ? node : node + "," + root(of: rest, from: first + 1 + base.count + exponent.count)
        }
        if let brackets = line.prefixMatch(of: /\(([0-9a-z])\)/) {
            let node = #"{"id":\#(first),"kind":"brackets","contents":[\#(root(of: brackets.1, from: first + 1))]}"#
            let rest = line[brackets.range.upperBound...]
            return rest.isEmpty ? node : node + "," + root(of: rest, from: first + 2)
        }
        let rest = line.dropFirst()
        if character == "/" {
            let one = #"{"id":\#(first + 1),"kind":"digit","digit":1}"#
            let under = root(of: rest, from: first + 2)
            return #"{"id":\#(first),"kind":"fraction","numerator":[\#(one)],"denominator":[\#(under)]}"#
        }
        let signs: [Character: String] = [
            ".": "decimalPoint", "+": "plus", "-": "minus", "*": "times", "=": "equals", "<": "less",
            ":": "defines",
        ]
        let kind =
            if let sign = signs[character] {
                #""\#(sign)""#
            } else if character.isNumber {
                #""digit","digit":\#(character)"#
            } else {
                #""name","name":"\#(character)""#
            }
        let node = #"{"id":\#(first),"kind":\#(kind)}"#
        return rest.isEmpty ? node : node + "," + root(of: rest, from: first + 1)
    }

    /// Saves them in `folder`, as the app does.
    func save(in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appending(path: "Worksheet.json"))
    }
}
