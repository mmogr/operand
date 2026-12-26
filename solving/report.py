"""Adds up what was asked, replied and judged, and prints it."""

from collections import Counter, namedtuple

from . import text
from .ask import CRASHED, LATE
from .judge import NONE
from .values import names

# One equation: its kind, the equation with the name it is solved for, and of
# each bridge asked the reply, the processor's seconds and the verdict.
Asked = namedtuple("Asked", "kind question replies seconds verdicts")
COLUMNS = ("asked", "refused", "", "right", "false", "never", "others", "seconds", "median", "over 5 s")
# How many lines of one list are printed.
MOST = 60


def _named(asked):
    equation, name = text.question(asked.question)
    return bool(names(equation) - {name})


def functions(part):
    """The functions and powers that are not whole of an equation, by head."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return set()
    own = {"power"} if part[0] == "pow" and not isinstance(part[2], int) else {part[0]}
    return (own - {"add", "mul", "div", "eq", "pow"}).union(*map(functions, part[1:]))


def _row(what, rows, at):
    verdicts = [one.verdicts[at] for one in rows]
    seconds = sorted(one.seconds[at] for one in rows)
    refused = sum(one.kind == "refused" for one in verdicts)
    return (what, len(rows), refused, "%d%%" % round(100 * refused / max(1, len(rows))),
            sum(one.kind == "right" for one in verdicts), sum(one.kind == "false" for one in verdicts),
            sum(one.never for one in verdicts), sum("others-are-not-listed" in one.replies[at] for one in rows),
            "%.1f" % sum(seconds), "%.2f" % seconds[len(seconds) // 2], sum(second > 5 for second in seconds))


def table(rows, at):
    """The figures of the bridge at `at`, by kind."""
    kinds = list(dict.fromkeys(one.kind for one in rows))
    lines = [_row(kind, [one for one in rows if one.kind == kind], at) for kind in kinds]
    for what, named in (("numbers alone", False), ("with other names", True)):
        these = [one for one in rows if _named(one) == named]
        lines += [_row(what, these, at)] if these else []
    lines.append(_row("all", rows, at))
    wide = max(len(line[0]) for line in lines)
    yield " ".join(["%-*s" % (wide, "")] + ["%8s" % column for column in COLUMNS])
    for line in lines:
        yield " ".join(["%-*s" % (wide, line[0])] + ["%8s" % value for value in line[1:]])


def reasons(rows, at):
    """Why the refusals are refusals, and what else is to be known of the
    figures: how often each sentence was the reply, and which functions the
    equations refused hold."""
    refused = [one for one in rows if one.verdicts[at].kind == "refused"]
    yield "refused, by the reply: " + _counted(Counter(one.verdicts[at].why[0] for one in refused))
    asked, held = Counter(), Counter()
    for one in rows:
        these = functions(text.question(one.question)[0])
        asked.update(these)
        held.update(these if one in refused else ())
    yield "refused, by what the equation holds: " + ", ".join(
        "%s %d of %d" % (head, held[head], count) for head, count in asked.most_common())
    others = Counter(one.verdicts[at].kind for one in rows)["unjudged"]
    unread = sum(one.verdicts[at].unread for one in rows)
    off = sum(one.verdicts[at].off for one in rows)
    yield "not judged: %d; judged by a search alone: %d; false only where a name is not a real number: %d" % (
        others, unread, off)


def _counted(counter):
    return ", ".join("%s %d" % pair for pair in counter.most_common()) or "none"


def false(rows, at):
    """Each false answer, with why it is."""
    for one in rows:
        verdict = one.verdicts[at]
        if verdict.kind == "false":
            yield "  %s: %s\n      %s\n      %s" % (one.kind, one.question, _short(one.replies[at]), verdict.why[0])


def _short(line, most=200):
    return line if len(line) <= most else line[:most] + " …"


def moved(rows):
    """What the second bridge does another way than the first: how many
    verdicts moved, each answer lost or made false, and the times."""
    pairs = Counter((one.verdicts[0].kind, one.verdicts[1].kind) for one in rows)
    yield "from the first to the second: " + _counted(Counter({
        "%s to %s" % pair: count for pair, count in pairs.items() if pair[0] != pair[1]}))
    worse = [one for one in rows if one.verdicts[1].kind != "right" and one.verdicts[0].kind == "right"
             or one.verdicts[1].kind == "false" != one.verdicts[0].kind]
    yield from ("  %s, now %s: %s\n      %s" % (one.verdicts[0].kind, one.verdicts[1].kind, one.question,
                                               _short(one.replies[1])) for one in worse[:MOST])
    kinds = list(dict.fromkeys(one.kind for one in rows))
    more = [kind for kind in kinds if _refused(rows, kind, 1) > _refused(rows, kind, 0)]
    yield "kinds with more refused than before: " + (", ".join(more) or "none")
    first, second = (sum(one.seconds[at] for one in rows) for at in (0, 1))
    yield "time: %.1f s and %.1f s, %+.0f %%" % (first, second, 100 * (second / max(first, .001) - 1))


def _refused(rows, kind, at):
    return sum(one.kind == kind and one.verdicts[at].kind == "refused" for one in rows)


def figures(rows, trees):
    """The whole report on one set of equations, for each bridge asked."""
    for at, tree in enumerate(trees):
        yield "\n%s" % tree
        yield from table(rows, at)
        yield from reasons(rows, at)
        found = list(false(rows, at))
        yield "false answers: %d" % len(found)
        yield from found[:MOST]
    if len(trees) > 1:
        yield ""
        yield from moved(rows)


def is_lost(before, after):
    """Whether a true "no solution" is said no more, or only of the real ones."""
    said, now = before[2:], after[2:]
    return now not in NONE or said == NONE[0] and now != said


def changes(rows, differences, marks):
    """What a run of the saved equations changed: each reply that is another
    answer, with why, and those that are the same written another way. `rows`
    hold the saved reply and the one now."""
    true = sum(mark.startswith("none") for mark in marks)
    unchanged = sum(one.replies[0] == one.replies[1] for one in rows)
    written = [one for one, why in zip(rows, differences) if one.replies[0] != one.replies[1] and not why]
    other = [(one, why) for one, why in zip(rows, differences) if why]
    lost = [one for one, mark in zip(rows, marks) if mark.startswith("none") and is_lost(*one.replies)]
    yield "%d replies: %d as saved, %d the same answer written another way, %d changed" % (
        len(rows), unchanged, len(written), len(other))
    moves = Counter("%s to %s" % (one.verdicts[0].kind, one.verdicts[1].kind) for one, _ in other)
    yield "changed, by the verdict on each: " + _counted(moves)
    late = sum(one.replies[1] in ("! " + LATE, "! " + CRASHED) for one in rows)
    yield "stopped for time, or crashed: %d; seconds: %.1f" % (late, sum(one.seconds[1] for one in rows))
    for one, why in other:
        yield "\n%s\n  was %s: %s\n  now %s: %s\n  %s%s" % (
            one.question, one.verdicts[0].kind, _short(one.replies[0]), one.verdicts[1].kind, _short(one.replies[1]),
            why,
            "; " + one.verdicts[1].why[0] if one.verdicts[1].kind == "false" else "")
    if written:
        yield "\nThe same answer written another way:"
        yield from ("%s\n  was %s\n  now %s" % (one.question, *map(_short, one.replies)) for one in written)
    if lost:
        yield "\nA true \"no solution\" that is lost, of %d: %d" % (true, len(lost))
        yield from ("  %s: %s" % (one.question, _short(one.replies[1])) for one in lost)
    else:
        yield "\nof %d true replies of \"no solution\" none is lost" % true
