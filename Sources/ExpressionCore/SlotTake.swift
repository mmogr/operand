/// The slots given for a kind, taken one role at a time as the kind asks for
/// them, so a slot the kind needs and does not get, and a slot it gets and
/// has no role for, are both refused.
struct SlotTake {
    private var remaining: [SlotRole: Slot] = [:]
    private var repeated: SlotRole?
    private let tag: KindTag

    init(_ slots: [(role: SlotRole, slot: Slot)], tag: KindTag) {
        self.tag = tag
        for (role, slot) in slots where remaining.updateValue(slot, forKey: role) != nil {
            repeated = repeated ?? role
        }
    }

    mutating func required(_ role: SlotRole) throws(TreeDecodingError) -> Slot {
        guard let slot = remaining.removeValue(forKey: role) else {
            throw .missingSlot(role.key, kind: tag.rawValue)
        }
        return slot
    }

    mutating func optional(_ role: SlotRole) -> Slot? {
        remaining.removeValue(forKey: role)
    }

    /// Both limits, or neither for an indefinite integral.
    mutating func limits() throws(TreeDecodingError) -> IntegralLimits? {
        switch (optional(.lowerLimit), optional(.upperLimit)) {
        case (let lower?, let upper?): IntegralLimits(lower: lower, upper: upper)
        case (nil, nil): nil
        case (_?, nil), (nil, _?): throw .oneLimit
        }
    }

    /// A matrix's cells: the bounds are checked on the roles before any
    /// row is made, and the first cell missing in reading order is named.
    mutating func cells() throws(TreeDecodingError) -> MatrixCells {
        var (rows, columns) = (0, 0)
        for case .cell(let row, let column) in remaining.keys {
            guard row < MatrixCells.maximumRows, column < MatrixCells.maximumColumns else {
                throw .matrixTooLarge
            }
            (rows, columns) = (max(rows, row + 1), max(columns, column + 1))
        }
        var cells: [[Slot]] = []
        for row in 0..<max(rows, 1) {
            var cellsOfRow: [Slot] = []
            for column in 0..<max(columns, 1) { cellsOfRow.append(try required(.cell(row: row, column: column))) }
            cells.append(cellsOfRow)
        }
        // Rows and columns are counted within the bounds above.
        return MatrixCells(cells)!
    }

    /// A system's rows: the bound is checked on the roles before any row is
    /// taken, and the first row missing from the top is named, the second where
    /// there is one alone.
    mutating func rows() throws(TreeDecodingError) -> SystemRows {
        var count = SystemRows.minimum
        for case .row(let row) in remaining.keys {
            guard row < SystemRows.maximum else { throw .tooManyRows }
            count = max(count, row + 1)
        }
        var rows: [Slot] = []
        for row in 0..<count { rows.append(try required(.row(row))) }
        // The count is within the bounds above.
        return SystemRows(rows)!
    }

    /// Refuses a role given twice, or one the kind did not ask for. The
    /// first by key, in alphabetical order, is named, so the refusal is the
    /// same on every run.
    func finish() throws(TreeDecodingError) {
        if let repeated { throw .unexpectedKey(repeated.key, place: tag.rawValue) }
        if let extra = remaining.keys.map(\.key).min() { throw .unexpectedKey(extra, place: tag.rawValue) }
    }
}
