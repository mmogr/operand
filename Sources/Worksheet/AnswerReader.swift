import EngineInterface
import ExpressionCore

/// Reads an engine's answer kept in the saved form (`SavedForm`), within
/// the bytes of its object. An answer this reader does not read whole, as
/// one with a sentence's key the table does not have, is let go rather than
/// refused, and its line waits for the engine again.
struct AnswerReader {
    let bytes: [UInt8]
    var position: Int
    /// Just after the answer's object.
    let end: Int
    /// The saved form's version. Version 1 says only whether a result was
    /// checked, and every check then was symbolic.
    let version: Int

    /// The expression the engine was asked about and its answer, or `nil`
    /// if the bytes up to `end` are not one in this form.
    mutating func answer() -> (asked: Structure, answer: Answer)? {
        guard take(#"{"asked":"#), let asked = structure() else { return nil }
        let answer: Answer
        if take(#","failed":""#) {
            let start = position
            while position < end, bytes[position] != UInt8(ascii: "\"") { position += 1 }
            guard let key = Self.text(bytes[start..<position]), let sentence = Sentence(rawValue: key),
                !SavedForm.notKept.contains(sentence), take("\"")
            else { return nil }
            answer = .failed(sentence)
        } else {
            guard take(#","forms":["#), let result = result() else { return nil }
            answer = .result(result)
        }
        guard take("}"), position == end else { return nil }
        return (asked, answer)
    }

    /// The forms of a result and how it was checked, after `"forms":[`.
    private mutating func result() -> EngineResult? {
        var forms: [EngineResult.Form] = []
        repeat {
            guard take(#"{"expression":"#), let expression = structure(), take(#","approximate":"#),
                let approximate = flag(), take("}")
            else { return nil }
            forms.append(EngineResult.Form(expression, isApproximate: approximate))
        } while take(",")
        guard let first = forms.first, take(#"],"checked":"#), let check = check() else { return nil }
        return EngineResult(first, otherForms: Array(forms.dropFirst()), check: check)
    }

    /// How a result was checked: in version 1 a flag, which says it was,
    /// symbolically, or was not; after it, `EngineResult.Check`'s raw value.
    private mutating func check() -> EngineResult.Check? {
        if version == 1 { return flag().map { $0 ? .symbolic : .unchecked } }
        guard take("\"") else { return nil }
        let start = position
        while position < end, bytes[position] != UInt8(ascii: "\"") { position += 1 }
        guard let text = Self.text(bytes[start..<position]), let check = EngineResult.Check(rawValue: text),
            take("\"")
        else { return nil }
        return check
    }

    private mutating func structure() -> Structure? {
        guard let (structure, after) = try? Structure.decodeExpression(in: bytes, at: position), after <= end else {
            return nil
        }
        position = after
        return structure
    }

    private mutating func flag() -> Bool? {
        if take("true") { return true }
        return take("false") ? false : nil
    }

    private mutating func take(_ text: String) -> Bool {
        let expected = Array(text.utf8)
        guard position <= end, bytes[position..<end].starts(with: expected) else { return false }
        position += expected.count
        return true
    }

    /// The text `bytes` hold as UTF-8, or `nil` if they are not UTF-8.
    static func text(_ bytes: ArraySlice<UInt8>) -> String? {
        var scalars = String.UnicodeScalarView()
        var iterator = bytes.makeIterator()
        var codec = UTF8()
        while true {
            switch codec.decode(&iterator) {
            case .scalarValue(let scalar): scalars.append(scalar)
            case .emptyInput: return String(scalars)
            case .error: return nil
            }
        }
    }
}
