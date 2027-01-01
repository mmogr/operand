import ExpressionCore

/// The cases of a result in their encoded form, inside a reply (`EngineCoding`) and
/// inside a line of a saved worksheet from version 10 on (`SavedForm`):
///
///     "cases":[{"checked":"symbolically","forms":[{"expression":E,"approximate":false},...]}]
///     "cases":[{"checked":...,"forms":[...],"remarks":["real-solutions-only"]}]
///     "cases":[{"where":[["ne","k",2]],"failed":"no-solution"},{"where":[["eq","k",2]],...}]
///     "cases":[{"where":[["some","a","b"]],...}],"others":"not-given"
///
/// A case with no `where` holds always, but for what its remarks say, and is the only
/// one. `others` is there only where some places are left out. `where` is as `EngineResult.Condition` writes it,
/// `checked` as `EngineResult.Check`'s raw value, `remarks` as
/// `EngineResult.Remark.Kind`'s, each once and in the order of its cases, and `failed`
/// names one of `EngineResult.Case.sentences` by its key. A key that names no such
/// sentence, or anything that is no answer or says one in another way than the one that
/// is taken (`AnswerShape.swift`), refuses the whole.
extension EngineResult {
    /// The cases, from `"cases":` on, or why they have none.
    public func encodedCases() throws(EngineCodingError) -> [UInt8] {
        var bytes = Array(#""cases":["#.utf8)
        for (index, one) in cases.enumerated() {
            if index > 0 { bytes.append(UInt8(ascii: ",")) }
            bytes += Array("{".utf8) + (try one.encoded()) + Array("}".utf8)
        }
        return bytes + Array((isWhole ? "]" : #"],"others":"not-given""#).utf8)
    }

    /// The result whose cases start at `start` in `bytes`, and the offset just after
    /// them. The bytes around it are the caller's.
    public static func decodeCases(
        in bytes: [UInt8], at start: Int
    ) throws(EngineCodingError) -> (result: Self, end: Int) {
        var reader = EnvelopeReader(bytes, at: start)
        let result = try reader.cases()
        return (result, reader.position)
    }
}

extension EngineResult.Case {
    fileprivate func encoded() throws(EngineCodingError) -> [UInt8] {
        var bytes: [UInt8] = []
        if let condition {
            do {
                bytes += Array(#""where":"#.utf8) + (try condition.encoded()) + Array(",".utf8)
            } catch {
                throw .structure(error)
            }
        }
        switch content {
        case .sentence(let sentence): return bytes + Array(#""failed":"\#(sentence.rawValue)""#.utf8)
        case .forms(let forms, let check, let remark):
            bytes += Array(#""checked":"\#(check.rawValue)","forms":["#.utf8)
            for (index, form) in forms.enumerated() {
                if index > 0 { bytes.append(UInt8(ascii: ",")) }
                bytes += Array(#"{"expression":"#.utf8) + (try EngineRequest.expression(form.expression))
                bytes += Array(#","approximate":\#(form.isApproximate)}"#.utf8)
            }
            return bytes + Array((remark.isEmpty ? "]" : #"],"remarks":\#(remark.encoded)"#).utf8)
        }
    }
}

extension EnvelopeReader {
    /// The cases of a result, from `"cases":` on.
    mutating func cases() throws(EngineCodingError) -> EngineResult {
        try expect(#""cases":"#)
        let cases = try list(allowsNone: false) { reader throws(EngineCodingError) in try reader.oneCase() }
        let isWhole = !take(#","others":"not-given""#)
        guard let result = EngineResult(cases: cases, isWhole: isWhole) else { throw .casesDoNotFit }
        return result
    }

    private mutating func oneCase() throws(EngineCodingError) -> EngineResult.Case {
        try expect("{")
        var condition: EngineResult.Condition?
        if take(#""where":"#) {
            condition = try self.condition()
            try expect(",")
        }
        if take(#""failed":"#) {
            let start = position
            guard let sentence = Sentence(rawValue: try string()) else { throw .unreadable(start) }
            try expect("}")
            return EngineResult.Case(.sentence(sentence), where: condition)
        }
        try expect(#""checked":"#)
        let check = try self.check()
        try expect(",")
        let forms = try self.forms(ofAnAnswer: true)
        let remark = take(#","remarks":"#) ? try self.remark() : []
        try expect("}")
        return EngineResult.Case(.forms(forms, check, remark), where: condition)
    }

    private mutating func remark() throws(EngineCodingError) -> EngineResult.Remark {
        let start = position
        let kinds = try list(allowsNone: false) { reader throws(EngineCodingError) in try reader.string() }
        guard let remark = EngineResult.Remark(rawValues: kinds) else { throw .unreadable(start) }
        return remark
    }
}
