import EngineInterface
import Worksheet

/// The other forms of an exact result the engine gave alone, which are asked for
/// on a request of their own (`FormsRequest`): at a tap on the answer, and with
/// no tap for a number that is as simple as it can be, whose decimal the line
/// shows.
extension Session {
    /// A tap on the answer of `line`, which turns it to its next form. An
    /// exact result the engine gave alone asks it for the result's other
    /// forms first (`LineState.formsToAsk`), once, and turns to the second
    /// when they come, and they are given to be saved. A second tap while
    /// they are on their way does nothing. Asking that ends with no reply,
    /// as when the line changes or another line asks for a result first,
    /// leaves the answer as it was, and the next tap asks again, as does one
    /// after an undo gives the answer back without them. A reply with no
    /// other form, or one set aside while the answer stands
    /// (`FormsRequest`), leaves it as it was, and no later tap on it asks.
    public func turn(_ line: Worksheet::Line) {
        guard let forms = line.state.formsToAsk else { return shown.turn(line) }
        ask(for: forms, of: line) { [self] error in
            if error == nil, let line = history.present.line(line.id) { shown.turnToSecond(line) }
            if error != nil, formsAsked[line.id] == forms { formsAsked[line.id] = nil }
        }
    }

    /// Asks for the other forms of each answer that is a number and says only the
    /// line again, as √2 does (`Line.decimalToAsk`), once no line waits: a request
    /// for a result, from any line, supersedes these, so they hold none up. The
    /// line has its answer already, and its decimal takes the place of the quiet
    /// mark when it comes. Those another line went ahead of are asked for again
    /// after it. An answer whose number has no decimal, as i, or that the engine
    /// could not give one of, keeps the mark and does not ask again.
    func askForDecimals() {
        guard history.present.asking.isEmpty else { return }
        for line in lines {
            guard let forms = line.decimalToAsk else { continue }
            ask(for: forms, of: line) { [self] error in
                guard error == .superseded || error == .cancelled, formsAsked[line.id] == forms else { return }
                formsAsked[line.id] = nil
                askForDecimals()
            }
        }
    }

    /// Asks for the other forms of the answer of the line `id`, a number whose
    /// decimal is shown where the number is too wide, as in the Variables panel. The
    /// line goes on showing it as it did.
    func askForDecimal(of id: LineID) {
        guard let line = history.present.line(id), let forms = line.state.formsToAsk else { return }
        ask(for: forms, of: line) { [self] error in
            if error != nil, formsAsked[id] == forms { formsAsked[id] = nil }
        }
    }

    /// Asks the engine for `forms`, those of the answer of `line`, unless that
    /// answer has asked already, and takes them in, and says once it has or why
    /// there were none.
    private func ask(
        for forms: FormsRequest, of line: Worksheet::Line, then: @escaping @MainActor (EngineError?) -> Void
    ) {
        guard formsAsked[line.id] != forms, case .answered(_, let request) = line.state else { return }
        formsAsked[line.id] = forms
        let recalculation = recalculation
        start {
            do throws(EngineError) {
                let found = try await recalculation.forms(forms, for: line.id)
                let before = self.history.present.line(line.id)?.state
                self.takingIn { self.history = self.history.takingForms(line.id, of: request, found) }
                let after = self.history.present.line(line.id)?.state
                if after?.formsToAsk != forms, self.formsAsked[line.id] == forms { self.formsAsked[line.id] = nil }
                guard let after, after != before else { return }
                then(nil)
                self.save()
            } catch {
                then(error)
            }
        }
    }
}
