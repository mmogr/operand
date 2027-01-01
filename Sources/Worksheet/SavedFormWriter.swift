import EngineInterface
import ExpressionCore

extension Worksheet {
    /// The worksheet in its saved form (`SavedForm`), or a refusal if it
    /// would take more than `SavedForm.maximumEncodedBytes`.
    public func saved() throws(SavedFormRefusal) -> [UInt8] {
        var writer = SavedFormWriter(version: savedVersion)
        writer.append("{\"version\":\(writer.version),\"next\":\(nextIdentity),\"sections\":[")
        for (index, section) in sections.enumerated() {
            if index > 0 { writer.append(",") }
            writer.append("{\"id\":\(section.id.value),\"title\":\"")
            writer.append(escaping: section.title)
            writer.append("\",\"lines\":[")
            for (offset, line) in section.lines.enumerated() {
                if offset > 0 { writer.append(",") }
                try writer.write(line)
                guard writer.bytes.count <= SavedForm.maximumEncodedBytes else {
                    throw .tooManyBytes(writer.bytes.count)
                }
            }
            writer.append("]}")
        }
        writer.append("]}")
        return writer.bytes
    }

    /// The version it is written in: the first that has all it holds, from
    /// version 4 on.
    private var savedVersion: Int {
        let lines = sections.flatMap(\.lines)
        if lines.contains(where: \.savesCases) { return SavedForm.version }
        if lines.contains(where: \.expression.holdsASystemOrAChain) { return SavedForm.versionWithNoCases }
        if lines.contains(where: \.savesACondition) { return SavedForm.versionWithNoSystem }
        if lines.contains(where: \.savesKindsOfARemark) { return SavedForm.versionWithNoCondition }
        if lines.contains(where: \.expression.holdsAComparison) { return SavedForm.versionWithNamedRemarks }
        return lines.contains(where: \.savesPoint) ? SavedForm.versionWithNoInequality : SavedForm.versionWithNoPoint
    }
}

extension Line {
    /// The engine's answer that is saved with the line, and what it was asked:
    /// the answer the line shows, or one read from a saved worksheet that
    /// it keeps while it waits for an input. One asked with a name in an
    /// argument replaced by its value is not kept, as it would be read
    /// back as the answer to the argument as it is written.
    fileprivate var savedAnswer: (answer: Answer, request: EngineRequest)? {
        if case .answered(let answer, let request) = state {
            return request.arguments == origin?.arguments ?? [] ? (answer, request) : nil
        }
        guard case .answered(let answer, let request) = saved else { return nil }
        return (answer, request)
    }

    /// Whether its answer is one that a version before 10 would not say, or say as
    /// another, or it solves for more than one name.
    fileprivate var savesCases: Bool {
        if origin?.asksForMoreThanAName == true { return true }
        guard case (.result(let result), let request)? = savedAnswer else { return false }
        return !result.isSaidBefore(of: request)
    }

    /// Whether its answer says where it holds, which no version before 8 does.
    fileprivate var savesACondition: Bool {
        guard case (.result(let result), _)? = savedAnswer else { return false }
        return result.onlyWhere != nil
    }

    /// Whether what is said beside its answer has no name in a version before 7.
    fileprivate var savesKindsOfARemark: Bool {
        guard case .result(let result) = savedAnswer?.answer else { return false }
        return result.remark.needsItsKindsWritten
    }
}

/// Writes the saved form in its one spelling.
private struct SavedFormWriter {
    /// The version it writes.
    let version: Int
    private(set) var bytes: [UInt8] = []

    init(version: Int) {
        self.version = version
    }

    mutating func write(_ line: Line) throws(SavedFormRefusal) {
        append("{\"id\":\(line.id.value),\"tree\":")
        bytes += line.expression.encoded
        if let plot = line.plot { append(",\"plot\":\(plot)") }
        if let range = line.range { append(",\"range\":\"\(range.lower.text):\(range.upper.text)\"") }
        if line.savesPoint, let point = line.point {
            for (key, coordinate) in [(",\"point\":[", point.across), (",", point.height)] {
                append(key + "{\"value\":")
                try append(coordinate.value)
                append(",\"rounded\":\(coordinate.isRounded)}")
            }
            append("]")
        }
        if let origin = line.origin {
            append(",\"origin\":{\"operation\":\"\(origin.operation.rawValue)\",\"arguments\":[")
            for (index, argument) in origin.arguments.enumerated() {
                if index > 0 { append(",") }
                try append(argument)
            }
            append("],\"source\":\(origin.source.value)}")
        }
        if let (answer, request) = line.savedAnswer { try write(answer, to: request) }
        append("}")
    }

    /// An answer of the engine, after a line's other keys; nothing for an
    /// answer the native arithmetic gave.
    private mutating func write(_ answer: Answer, to request: EngineRequest) throws(SavedFormRefusal) {
        switch answer {
        case .result(let result):
            append(",\"answer\":{\"asked\":")
            try append(request.expression)
            append(",")
            if version >= 10 {
                do { bytes += try result.encodedCases() } catch { throw .structureTooLarge }
            } else if let sentence = result.sentence {
                append("\"failed\":\"\(sentence.rawValue)\"")
            } else {
                try writeBefore(result)
            }
            append("}")
        case .failed(let sentence) where !SavedForm.notKept.contains(sentence):
            append(",\"answer\":{\"asked\":")
            try append(request.expression)
            append(",\"failed\":\"\(sentence.rawValue)\"}")
        case .number, .divisionByZero, .tooLarge, .failed: break
        }
    }

    /// A result as a version before 10 says it, of one case.
    private mutating func writeBefore(_ result: EngineResult) throws(SavedFormRefusal) {
        append("\"forms\":[")
        for (index, form) in result.forms.enumerated() {
            append(index > 0 ? ",{\"expression\":" : "{\"expression\":")
            try append(form.expression)
            append(",\"approximate\":\(form.isApproximate)}")
        }
        append("],\"checked\":\"\(result.check.rawValue)\"")
        if version >= 7 {
            if !result.remark.isEmpty { append(",\"remarks\":\(result.remark.encoded)") }
        } else if let name = result.remark.savedName {
            append(",\"remark\":\"\(name)\"")
        }
        if let condition = result.onlyWhere { try append(condition) }
    }

    mutating func append(_ text: String) {
        bytes += text.utf8
    }

    /// A structure as its encoded form writes the expression, or a refusal
    /// if it is past the form's bounds.
    private mutating func append(_ structure: Structure) throws(SavedFormRefusal) {
        do {
            bytes += try structure.encodedExpression()
        } catch {
            throw .structureTooLarge
        }
    }

    /// Where a result holds, or a refusal if it has a structure past the
    /// form's bounds.
    private mutating func append(_ condition: EngineResult.Condition) throws(SavedFormRefusal) {
        append(",\"only-where\":")
        do {
            bytes += try condition.encoded(.before)
        } catch {
            throw .structureTooLarge
        }
    }

    /// A title, with `"` and `\` escaped.
    mutating func append(escaping title: String) {
        for scalar in title.unicodeScalars {
            if scalar == "\\" || scalar == "\"" { bytes.append(UInt8(ascii: "\\")) }
            bytes += String(scalar).utf8
        }
    }
}

extension Origin {
    /// Whether it solves for a matrix, or for names together, which no app that saves
    /// a version before 10 asks for.
    var asksForMoreThanAName: Bool {
        guard operation == .solve else { return false }
        return arguments.contains { if case .name = $0 { false } else { Unknowns($0) != nil } }
    }
}
