import Plotting

extension GraphModel {
    /// That the curve `id` is the same as one drawn before it, along the part
    /// of the axis the engine has shown it for, or `nil`. It names the first
    /// such curve by its colour and dash.
    ///
    /// It says from where to where, as x and |x| are the same from 1 to 3 and
    /// not from −3 to 3: so it stays true, and stays, while the window moves.
    /// The ends are said again only once the graph has rested and been asked
    /// about, and never when that shows nothing more.
    public func likeness(of id: Int) -> String? {
        guard let place = curves.firstIndex(where: { $0.id == id }),
            let other = curves[..<place].first(where: { alike[[$0.id, id]] != nil }),
            let spans = alike[[other.id, id]], let first = spans.first, let last = spans.last,
            let lower = RoundedSpan(inside: first)?.lower, let upper = RoundedSpan(inside: last)?.upper
        else { return nil }
        let name = other.height?.variable ?? curves[place].height?.variable ?? Self.usualName
        let along =
            spans.count == 1
            ? "from \(name.text) = \(lower.text) to \(upper.text)"
            : "along parts of \(name.text) from \(lower.text) to \(upper.text)"
        return "The same as the \(other.style.spoken) curve \(along), wherever both have a value."
    }
}
