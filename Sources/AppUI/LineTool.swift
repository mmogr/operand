import ExpressionCore
import Operations

/// One of the tools for the edited line, as the bubble beside it (`ToolsBubble`)
/// shows it: what it is called, and what a tap on it does.
struct LineTool: Identifiable {
    enum Kind: Hashable {
        /// What a tap does something with, in amber.
        case action
        /// A level of the selection's path, ringed while it is the one selected.
        case level(isSelected: Bool)
        /// Why no operation is offered, which a tap does nothing with.
        case reason
        /// Delete, a bin, which stays in sight as the others scroll.
        case delete
    }

    let kind: Kind
    /// What a test finds it by.
    let id: String
    let text: String
    /// What VoiceOver reads, where it is not `text`.
    var name: String?
    /// What a long press does, for a tool that has one.
    var hold: (() -> Void)?
    var action: () -> Void = {}
}

/// What the bubble beside the edited line holds. With a selection it is Plot
/// when the whole line can be plotted, the operations, or why there are none, the
/// likeliest first, so Plot is after Solve for an equation that is not `y = …`,
/// the path of the selection, and Delete when the whole of the line is
/// selected. With none it is what solves the system the cursor is in, and Plot, the edits of
/// that or of a matrix and the whole line, once the button at the line's end has asked
/// for them, and the suggestions for the cursor's slot. A system has "Other letters…"
/// after Solve, where there are others.
extension Session {
    /// The tools, in order, and none while there is nothing to offer. A tap on
    /// Plot sends `plot`, and a long press on it or on an operation sends its
    /// entry of Help to `showExample`.
    func tools(plot: @escaping () -> Void, showExample: @escaping (HelpEntry) -> Void) -> [LineTool] {
        if choosing != nil { return [] }
        return editor.selection == nil
            ? caretTools(plot: plot, showExample: showExample) : selectionTools(plot: plot, showExample: showExample)
    }

    private func caretTools(
        plot: @escaping () -> Void, showExample: @escaping (HelpEntry) -> Void
    ) -> [LineTool] {
        let edits = editor.showsMatrixEdits ? editor.matrixEdits : []
        let solving = edits.isEmpty ? [] : systemOffers
        return badges(solving, showExample: showExample) { self.runOnSystem($0) }
            + (solving.isEmpty ? [] : otherLetters)
            + (offersPlot ? [plotting(plot, showExample: showExample)] : [])
            + edits.map { edit in
                LineTool(kind: .action, id: "matrix \(edit.name)", text: edit.name, action: { self.apply(edit) })
            }
            + editor.suggestions.map { suggestion in
                LineTool(
                    kind: .action, id: "suggestion \(suggestion.text)", text: suggestion.text, name: suggestion.name,
                    action: { self.choose(suggestion) })
            }
            + (edits.isEmpty
                ? []
                : [LineTool(kind: .action, id: "select line", text: "Select line", action: { self.selectLine() })])
    }

    private func selectionTools(
        plot: @escaping () -> Void, showExample: @escaping (HelpEntry) -> Void
    ) -> [LineTool] {
        var tools = badges(offers, showExample: showExample) { self.run($0) } + otherLetters
        if offersPlot {
            // An equation is likelier to be solved, but for `y = …`, which is a function.
            let isSolvedFirst =
                switch history.present.line(editing)?.curve {
                case .plane, .rows: true
                default: false
                }
            tools.insert(plotting(plot, showExample: showExample), at: isSolvedFirst ? tools.count : 0)
        }
        if let noOffers { tools.append(LineTool(kind: .reason, id: "no operation", text: noOffers)) }
        tools += editor.path.map { level in
            LineTool(
                kind: .level(isSelected: level.selection == editor.selection), id: "path \(level.name)",
                text: level.name, action: { self.select(level) })
        }
        if offersDelete {
            tools.append(
                LineTool(kind: .delete, id: "delete line", text: "Delete", action: { self.delete(self.editing) }))
        }
        return tools
    }

    /// The operations offered, which a tap runs and a long press shows the example of.
    private func badges(
        _ offers: [Offer], showExample: @escaping (HelpEntry) -> Void, run: @escaping (Offer) -> Void
    ) -> [LineTool] {
        offers.map { offer in
            let example = HelpEntry.all.first { $0.id == offer.operation.rawValue }
            return LineTool(
                kind: .action, id: "badge \(offer.badge)", text: offer.badge, name: Said.spoken(offer.badge),
                hold: { example.map(showExample) }, action: { run(offer) })
        }
    }

    private func plotting(
        _ plot: @escaping () -> Void, showExample: @escaping (HelpEntry) -> Void
    ) -> LineTool {
        let name = HelpEntry.plot.name
        return LineTool(kind: .action, id: "badge \(name)", text: name, hold: { showExample(.plot) }, action: plot)
    }

    /// What opens the choice of letters to solve for, where there is one.
    private var otherLetters: [LineTool] {
        guard letterChoice != nil else { return [] }
        let tool = LineTool(
            kind: .action, id: "other letters", text: "Other letters…", name: "Solve for other letters",
            action: { self.chooseLetters() })
        return [tool]
    }
}
