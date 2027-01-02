import ExpressionCore
import Operations
import Worksheet

/// Choosing which letters a system is solved for, for the tool that says "Other letters…".
/// While they are chosen the keypad types nothing, and the line keeps its caret or selection.
/// It is the session's and not the worksheet's: a letter turned on or off is no step to undo
/// and is not saved.
///
/// `EXE` adds the line, as any badge does, once a letter is chosen. Cancel, a touch on any
/// line and an undo each close it and add nothing, as they do for what goes in place of a name
/// (`SessionReplacement.swift`).
extension Session {
    /// Whether a row above the keypad asks for something: what goes in place of a name, or
    /// which letters to solve for.
    var isAsking: Bool { replacing != nil || choosing != nil }

    /// Closes what is asked for, if anything is, and adds nothing.
    func stopAsking() {
        choosing = nil
        cancelReplacement()
    }

    /// The level of the whole of the edited line where it is a system, whatever is selected:
    /// what its tools work on while the caret is in it.
    var system: SelectionLevel? {
        guard !isAsking, editor.tree.holdsASystem else { return nil }
        let whole = Selection(slot: .root, range: 0..<editor.tree.root.nodes.count)
        return editor.tree.path(from: whole, with: editor.names).first
    }

    /// What solves the system that the caret is in.
    var systemOffers: [Offer] {
        system.flatMap { level in history.present.line(editing)?.offers(for: level) } ?? []
    }

    /// Solves the whole of the system that the caret is in.
    func runOnSystem(_ offer: Offer) {
        if let system { run(offer, on: system.selection) }
    }

    /// Has the line that was just added to solve a system shown, and puts the system's tools
    /// away with its selection: that line is as tall as it is, so the bubble would be over the
    /// name or the answer.
    func showSolved() {
        solved = lines.drop { $0.id != editing }.dropFirst().first?.id
        editor.clearSelection()
        editor.showsMatrixEdits = false
    }

    /// The letters that can be chosen for the edited line, with the caret in it or the whole of
    /// it selected; `nil` where there is no choice (`LetterChoice`).
    var letterChoice: LetterChoice? {
        guard let system, let line = history.present.line(editing),
            editor.selection == nil || editor.selection == editor.path.last?.selection
                || editor.selection == system.selection
        else { return nil }
        return LetterChoice(on: system, in: line)
    }

    /// Asks which letters to solve for. A drag of a slider ends, as a value it gave a letter
    /// would be one to choose no more.
    func chooseLetters() {
        guard let choice = letterChoice else { return }
        endSliding()
        choosing = choice
    }

    /// Turns `name` on or off among those chosen.
    func toggle(_ name: Name) { choosing?.toggle(name) }

    /// Adds the line that solves the system for the letters chosen, and closes the choice;
    /// nothing while none is chosen.
    func solveForChosen() {
        guard let choice = choosing, let offer = choice.offer,
            let change = try? history.present.operating(offer, on: choice.selection, in: choice.source)
        else { return }
        choosing = nil
        apply(change)
        showSolved()
    }
}
