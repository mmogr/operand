import ExpressionCore

/// What a line is worked out from, by name, and which lines above it say
/// what each name is: found again from the lines as they are read whenever
/// it is asked for.
extension Line {
    /// The names the line is worked out from: those free in what it says and
    /// in what an operation puts in place of a name, and the functions it
    /// calls. A definition's own name and its parameters are not among them,
    /// and a line that does not read uses none.
    var uses: Set<Name> {
        guard var structure = try? expression.read(with: names) else { return [] }
        var parameters: Set<Name> = []
        if origin == nil, case .operation(.define, let parts) = structure {
            structure = parts[1]
            if case .function(_, let given) = parts[0] { parameters = Set(given.flatMap { Measure($0).free }) }
        }
        let read = [structure] + (origin.flatMap { made in made.replacementIndex.map { [made.arguments[$0]] } } ?? [])
        return Set(read.map { Measure($0) }.flatMap { $0.free + $0.functions }).subtracting(parameters)
    }
}

extension Section {
    /// The lines that define a name the lines at `indices` use, directly or
    /// through other definitions, with what each of them uses, from the last
    /// up. A name's second definition defines nothing, so it is left out.
    func definitions(usedBy indices: Set<Int>) -> [(index: Int, uses: Set<Name>)] {
        var needed: Set<Name> = []
        var found: [(index: Int, uses: Set<Name>)] = []
        for (index, line) in lines.enumerated().reversed() {
            let defines = line.origin == nil && line.expression.nameDefined.map(needed.contains) == true
            guard defines || indices.contains(index) else { continue }
            let uses = line.uses
            if defines {
                if case .refused(.definedTwice) = line.state { continue }
                found.append((index, uses))
            }
            needed.formUnion(uses)
        }
        return found
    }
}
