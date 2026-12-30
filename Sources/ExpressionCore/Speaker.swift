/// A part of a spoken form, and what is known of it that decides how the
/// phrase around it is said.
struct Spoken {
    let text: String
    /// One number, letter or constant, which needs no end word after it.
    var isLeaf = false
    /// A number, so a factor after another is joined by "times".
    var isNumber = false
    /// Said with "negative" first, so as a power's base or a factorial's
    /// operand it is grouped: "negative 2 squared" is −(2²).
    var isSigned = false
    /// The phrase closed by its end word, when `text` is the short one,
    /// for a factor with another after it: "1 over 2 x" would sound like
    /// 1 over 2x.
    var closed: String?

    /// The text for a factor followed by another.
    var beforeAFactor: String { closed ?? text }
}

/// The phrases of templates and operations, said the same way whether
/// their parts come from a reading or from the tree.
struct Speaker {
    let language: SpokenLanguage

    func say(_ phrase: Phrase, _ parts: Spoken...) -> Spoken { Spoken(text: language.text(phrase, parts.map(\.text))) }

    /// The short phrase when every part is a leaf, else the one closed by an
    /// end word.
    private func closed(_ short: Phrase, _ long: Phrase, _ parts: [Spoken], leaves: [Spoken]) -> Spoken {
        let closed = language.text(long, parts.map(\.text))
        guard leaves.allSatisfy(\.isLeaf) else { return Spoken(text: closed) }
        return Spoken(text: language.text(short, parts.map(\.text)), closed: closed)
    }

    func bracketed(_ part: Spoken) -> Spoken { say(.bracketed, part) }

    /// A leaf with no sign as it is, and anything else in brackets.
    func operand(_ part: Spoken) -> Spoken { part.isLeaf && !part.isSigned ? part : bracketed(part) }

    func fraction(_ numerator: Spoken, _ denominator: Spoken) -> Spoken {
        closed(.shortFraction, .fraction, [numerator, denominator], leaves: [numerator, denominator])
    }

    func power(_ base: Spoken, _ exponent: Spoken) -> Spoken {
        let base = operand(base)
        if exponent.isNumber, exponent.text == "2" { return say(.squared, base) }
        if exponent.isNumber, exponent.text == "3" { return say(.cubed, base) }
        return closed(.shortPower, .power, [base, exponent], leaves: [exponent])
    }

    func root(_ index: Spoken?, _ radicand: Spoken) -> Spoken {
        guard let index else { return closed(.shortSquareRoot, .squareRoot, [radicand], leaves: [radicand]) }
        if index.isNumber, index.text == "3" {
            return closed(.shortCubeRoot, .cubeRoot, [radicand], leaves: [radicand])
        }
        return say(.root, index, radicand)
    }

    func absoluteValue(_ contents: Spoken) -> Spoken {
        closed(.shortAbsoluteValue, .absoluteValue, [contents], leaves: [contents])
    }

    func factorial(_ part: Spoken) -> Spoken { say(.factorial, operand(part)) }

    /// A number as an angle: "30 degrees", "1 degree". It is said as one
    /// number, so it needs no end word and a factor after it is joined by
    /// "times".
    func degrees(_ number: Spoken) -> Spoken {
        Spoken(
            text: language.text(number.text == "1" ? .degree : .degrees, number.text), isLeaf: true, isNumber: true)
    }

    func function(_ name: Name, _ arguments: Spoken) -> Spoken {
        let name = Spoken(text: language.functionNames[name.text] ?? name.text)
        return closed(.shortFunction, .function, [name, arguments], leaves: [arguments])
    }

    func integral(_ limits: (lower: Spoken, upper: Spoken)?, _ integrand: Spoken, _ variable: Spoken) -> Spoken {
        guard let limits else { return say(.integral, integrand, variable) }
        return say(.definiteIntegral, limits.lower, limits.upper, integrand, variable)
    }

    func sum(_ head: Head, _ variable: Spoken, _ lower: Spoken, _ upper: Spoken, _ body: Spoken) -> Spoken {
        let (short, long) = head == .sum ? (Phrase.shortSum, Phrase.sum) : (.shortProduct, .product)
        return closed(short, long, [variable, lower, upper, body], leaves: [body])
    }

    /// A limit, from `side` when it is taken from one.
    func limit(_ variable: Spoken, _ target: Spoken, _ body: Spoken, from side: LimitSide?) -> Spoken {
        let (short, long): (Phrase, Phrase) =
            switch side {
            case nil: (.shortLimit, .limit)
            case .left: (.shortLimitFromLeft, .limitFromLeft)
            case .right: (.shortLimitFromRight, .limitFromRight)
            }
        return closed(short, long, [variable, target, body], leaves: [body])
    }

    func derivative(_ variable: Spoken, _ body: Spoken) -> Spoken {
        closed(.shortDerivative, .derivative, [variable, body], leaves: [body])
    }

    /// A matrix by its size and then its rows, so a 2 by 3 and a 3 by 2
    /// matrix of the same entries, and a row and a tuple, are told apart.
    func matrix(_ rows: [[Spoken]]) -> Spoken {
        let spokenRows = rows.enumerated().map {
            language.text(.matrixRow, String($0.offset + 1), list($0.element).text)
        }
        return Spoken(
            text: language.text(
                .matrix, String(rows.count), String(rows.first?.count ?? 0), spokenRows.joined(separator: ", ")))
    }

    /// A system by how many rows it has and then each of them, as `rows` says
    /// them, by its place among them. Each row is a sentence of its own, so a
    /// chain in one is not heard to run on into the next. The rows are said to
    /// be equations where none has an inequality's sign.
    func system(_ rows: [Spoken], areEquations: Bool) -> Spoken {
        let spokenRows = rows.enumerated().map {
            language.text(.systemRow, String($0.offset + 1), String(rows.count), $0.element.text)
        }
        let count = language.text(areEquations ? .systemOfEquations : .systemOfRows, String(rows.count))
        return Spoken(text: ([count] + spokenRows).joined(separator: ". "))
    }

    /// Parts joined by "comma".
    func list(_ parts: [Spoken]) -> Spoken {
        Spoken(
            text: parts.map(\.text).joined(separator: " \(language.text(.comma)) "),
            isLeaf: parts.count == 1 && parts[0].isLeaf)
    }

    /// A run of digits and points as a number: a long whole part grouped in
    /// threes, and the digits after a point one at a time.
    func number(_ text: String) -> Spoken {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        var words: [String] = []
        if !parts[0].isEmpty { words.append(grouped(parts[0])) }
        for part in parts.dropFirst() {
            words.append(language.text(.decimalPoint))
            if !part.isEmpty { words.append(part.map(String.init).joined(separator: " ")) }
        }
        return Spoken(text: words.joined(separator: " "), isLeaf: true, isNumber: true)
    }

    private func grouped(_ digits: String) -> String {
        guard digits.count >= language.groupedFrom else { return digits }
        var groups: [Substring] = []
        var end = digits.endIndex
        while end > digits.startIndex {
            let start = digits.index(end, offsetBy: -3, limitedBy: digits.startIndex) ?? digits.startIndex
            groups.insert(digits[start..<end], at: 0)
            end = start
        }
        return groups.joined(separator: language.groupSeparator)
    }
}
