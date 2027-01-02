import Worksheet

/// Sections on the session: a divider from the keypad, a title edited in
/// place, and a section folded away by a tap on its divider.
extension Session {
    /// Divides the section before the line the keypad edits, which stays
    /// the one it edits, now first in a new untitled section
    /// (`Change.divideSection(before:)`). Nothing while a replacement is
    /// filled in, as a slot holds no divider, or letters are chosen.
    public func insertDivider() {
        guard !isAsking else { return }
        apply(.divideSection(before: editing))
    }

    /// Gives the section `id` the title `title`, if `Section.isTitle(_:)`
    /// allows it. Edits to one title one after another are one step.
    public func retitle(_ id: SectionID, _ title: String) {
        if retitling?.section != id {
            gestures += 1
            retitling = (id, Gesture(gestures))
        }
        apply(.retitleSection(id, title: title), gesture: retitling?.gesture)
    }

    /// Folds the section `id` away, or unfolds it.
    public func toggle(_ id: SectionID) {
        folding.toggle(id)
    }
}
