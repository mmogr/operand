"""Adds up what was asked, replied and judged, and prints it."""

import os
from collections import Counter, namedtuple

from . import cases, text
from .ask import CRASHED, FINDS, LATE, NO_METHOD
from .judge import NONE
from .values import names

# One equation: its kind, the equation with the name it is solved for, and of
# each bridge asked the reply, the processor's seconds, the verdict and why the
# method declines, FINDS where it does not.
Asked = namedtuple("Asked", "kind question replies seconds verdicts declines")
COLUMNS = ("asked", "refused", "", "right", "false", "narrow", "never", "others", "seconds", "median", "over 5 s")
# How many lines of one list are printed.
MOST = 60
# The modules of the bridge that are solve's method, which ADR 0012 has stay
# small: their lines are counted, and held.
METHOD = ("inner", "rows", "rewrites", "stands", "decide", "limits")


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
            sum(bool(one.narrow) for one in verdicts), sum(one.never for one in verdicts),
            sum("others-are-not-listed" in one.replies[at] for one in rows),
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


def method(rows, at):
    """Why solve's own method declines the equations refused, each counted
    once, and how much it declines when it is asked alone."""
    if is_not_asked(rows, at):
        yield "this bridge has no method that says why it declines"
        return
    refused = [one for one in rows if one.verdicts[at].kind == "refused"]
    declined = Counter(one.declines[at] for one in refused if one.declines[at] != FINDS)
    yield "the method, of the %d refused: declines %d and does not decline %d" % (
        len(refused), sum(declined.values()), len(refused) - sum(declined.values()))
    yield from ("  %4d  %s" % (count, why) for why, count in declined.most_common())
    for what, named in (("numbers alone", False), ("with other names", True)):
        these = [one for one in rows if _named(one) == named]
        alone = [one for one in these if one.declines[at] != FINDS]
        both = [one for one in alone if one.verdicts[at].kind == "refused"]
        if these:
            yield "the method alone, %s: declines %d of %d, %d%%; refused by solve too %d, %d%%" % (
                what, len(alone), len(these), _percent(alone, these), len(both), _percent(both, these))


def is_not_asked(rows, at):
    """Whether a bridge has no method to ask, as one from before it has none, and
    as it seems where what ask.py uses of it goes by another name."""
    return any(one.declines[at] == NO_METHOD for one in rows)


def unforeseen(tree, raised):
    """What the method of a bridge raised that it was not written for, which is
    a fault of it to mend: each equation asked, with the names."""
    yield "the method was not written for what it met in %d of those asked: %s" % (len(raised), tree)
    yield from ("  %s: %s" % pair for pair in raised[:MOST])


def _percent(some, of):
    return round(100 * len(some) / len(of))


def _counted(counter):
    return ", ".join("%s %d" % pair for pair in counter.most_common()) or "none"


def false(rows, at):
    """Each false answer, with why it is."""
    for one in rows:
        verdict = one.verdicts[at]
        if verdict.kind == "false":
            yield "  %s: %s\n      %s\n      %s" % (one.kind, one.question, _short(one.replies[at]), verdict.why[0])


def narrow(rows, at):
    """Each answer that says it holds at fewer values of the names than it does, with one that it leaves out."""
    for one in rows:
        if one.verdicts[at].narrow:
            yield "  %s: %s\n      %s\n      holds at %s" % (
                one.kind, one.question, _short(one.replies[at]), one.verdicts[at].narrow)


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
        yield from method(rows, at)
        found = list(false(rows, at))
        yield "false answers: %d" % len(found)
        yield from found[:MOST]
        found = list(narrow(rows, at))
        yield "answers that say they hold at fewer values than they do: %d" % len(found)
        yield from found[:MOST]
    if len(trees) > 1:
        yield ""
        yield from moved(rows)


# What a change to solve may be, and how many misses mended by `other`, one after
# another, show ADR 0012 wrong. A `step` makes the method and mends no miss.
WAYS, TOO_MANY = ("row", "rewrite", "other", "step"), 3


def mended(changes, steps):
    """What the changes to solve were, of the lines of mended.txt, and whether
    ADR 0012's test on the last of them is met. `steps` are the issues the
    decision names as steps, and no other is one."""
    ways = []
    for issue, _, way in changes:
        if not issue.isdigit() or way not in WAYS:
            raise ValueError("mended.txt has #%s as %s, and not as one of %s" % (issue, way, ", ".join(WAYS)))
        if way == "step" and issue not in steps:
            raise ValueError("mended.txt has #%s as a step, and ADR 0012 does not name it as one" % issue)
        ways.append(way)
    misses, last = [way for way in ways if way != "step"], 0
    while last < len(misses) and misses[-1 - last] == "other":
        last += 1
    said = ", which shows ADR 0012 wrong" if last >= TOO_MANY else ", of the %d that show ADR 0012 wrong" % TOO_MANY
    return "changes to solve: %s; of the misses, the last %d mended by neither a row nor a rewrite%s" % (
        _counted(Counter(ways)), last, said)


def lines(root):
    """How many lines the modules of solve's method have, in the tree `root`."""
    count = 0
    for name in METHOD:
        with open(os.path.join(root, "bridge", name + ".py"), encoding="utf-8") as handle:
            count += len(handle.readlines())
    return count


def over(counts, held):
    """What to say of each figure that is not the one held for it, and whether
    any is past it: more equations refused, false, narrow or declined than before, or
    more lines in the method."""
    said = ["%s: %d, and solving/held.txt holds %d%s" % (
        name, count, held[name], "" if count > held[name] else ": put the lower figure there")
        for name, count in counts.items() if count != held[name]]
    return said, any(count > held[name] for name, count in counts.items())


def is_lost(before, after):
    """Whether a true "no solution" is said no more of the first case, or only of the real ones."""
    said, now = cases.none(before), cases.none(after)
    return now is None or said == NONE[0] and now != said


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
