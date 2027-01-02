"""The parts of a run, each started in a process of its own by
scripts/measure_solve.sh with the repository's folder, the folder python.lock's
archives are installed in, the part's name and its arguments:

    draw <set> <seed> <count> <equations>    what is to be asked, a line each
    ask <tree> <equations> <replies> <index>    one share of it, of the bridge of a tree
    judge <equations> <verdicts> <index> <replies>...    the verdicts on a share, one for each bridge
    report <set> <seed> <equations> <write> <tree>=<replies>=<verdicts>...

and the same for several unknowns together, whose parts are several.py's.

The sets: `grammar`, `written`, `saved` and `held`, which is what `make
test-solve` asks. A share is every line whose number leaves `index` when it is
divided by SHARES. Lines hold their parts apart by tabs, as saved.txt does.
"""

import os
import re
import signal
import sys

root, engine, part, arguments = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
sys.path[:0] = [root, os.path.join(engine, "sympy"), os.path.join(engine, "mpmath")]

from solving import ask, cases, curves, draws, forms, judge, matrices, report, several, systems, text, wide  # noqa: E402

HERE = os.path.join(root, "solving")
SAVED, SEEDS, HELD, MENDED = (os.path.join(HERE, name + ".txt") for name in ("saved", "seeds", "held", "mended"))
DECISION = os.path.join(root, "docs", "adr", "0012-solve-is-one-method-with-rows.md")
SHARES = 3
# The marks of a true "no solution" in saved.txt; the second takes too long to
# ask for each time.
TRUE = ("none", "none-slow")
# The processor's seconds one request is given, one for a saved equation, whose
# reply is known, and one verdict.
LIMIT, KNOWN, JUDGED = 10, 30, 60
# In the place of the verdicts on a saved equation whose reply is as saved.
SAME = "as saved"


def rows(path):
    """The lines of a file as lists of their parts, without its comments."""
    with open(path, encoding="utf-8") as handle:
        return [line.rstrip("\n").split("\t") for line in handle if line.strip() and not line.startswith("#")]


def _write(path, lines):
    with open(path, "w", encoding="utf-8") as handle:
        for line in lines:
            handle.write("\t".join(line) + "\n")
            handle.flush()


def seeds():
    """The seeds used already."""
    return {int(line[0].split()[0]) for line in rows(SEEDS)}


def steps():
    """The issues that ADR 0012 names as steps, each first in a row of its table."""
    with open(DECISION, encoding="utf-8") as handle:
        return re.findall(r"^\| #(\d+) \|", handle.read(), re.MULTILINE)


def held():
    """What `make test-solve` holds the figures to, by name."""
    return {name: int(number) for name, number in (line[0].split() for line in rows(HELD))}


def draw(chosen, seed, count, out):
    """Each line: a kind, an equation, a mark and a saved reply, the last two
    empty but in a saved equation's."""
    marked = []
    if chosen in ("saved", "held"):
        marked = [["saved", asked, mark, reply] for mark, asked, reply in rows(SAVED)]
    if chosen == "saved":
        _write(out, marked)
        return
    if chosen == "held":
        found = draws.drawn(held()["seed"], held()["count"])
        marked = [line for line in marked if line[2] == TRUE[0]]
    else:
        found = {"grammar": draws, "written": forms}[chosen].drawn(int(seed) if seed else max(seeds()) + 1, int(count))
    _write(out, [[kind, asked, "", ""] for kind, asked in found] + marked)


def _share(path, index):
    return rows(path)[int(index)::SHARES]


def asked(tree, equations, out, index):
    # The bridge asked is the tree's, and everything else this one's.
    sys.path[0] = tree
    lines = _share(equations, index)
    found = list(ask.replies([(line[1], KNOWN if line[3] else LIMIT) for line in lines]))
    # Of a saved equation the reply alone is wanted.
    why = ask.reasons([(line[1], LIMIT) for line in lines if not line[3]])
    _write(out, ([reply, "%.3f" % seconds, *_joined(raised, ("", "") if line[3] else next(why))]
                 for line, (reply, seconds, raised) in zip(lines, found)))


def _joined(raised, reason):
    """The reason the method declines, and what it raised in the two askings."""
    return reason[0], " ".join(dict.fromkeys(raised.split() + reason[1].split()))


def _judged(question, reply):
    return judge.timed(*text.question(question), reply, JUDGED, cases.judged)


def judged(equations, out, index, *replies):
    """A line for each equation, a verdict in it for each bridge asked. Of a
    saved equation the saved reply is judged too, where the one now differs."""
    signal.signal(signal.SIGPROF, judge.stop)
    lines = []
    for line, *given in zip(_share(equations, index), *map(rows, replies)):
        found = [one[0] for one in given]
        if line[3]:
            found = [line[3], *found] if found[0] != line[3] else []
        lines.append([judge.line(_judged(line[1], reply)) for reply in found] or [SAME])
    _write(out, lines)


def _gathered(equations, files):
    """The replies and verdicts of the shares, in the order of the equations."""
    lines, found = rows(equations), []
    shares = [[rows("%s.%d" % (path, index)) for index in range(SHARES)] for path in files]
    for number, line in enumerate(lines):
        found.append((line, [share[number % SHARES][number // SHARES] for share in shares]))
    return found


def reported(chosen, seed, equations, write, verdicts, *trees):
    names = [pair.split("=")[0] for pair in trees]
    found = _gathered(equations, [pair.split("=")[1] for pair in trees] + [verdicts])
    saved = [report.Asked(line[0], line[1], [line[3], replies[0][0]], [0, float(replies[0][1])],
                          [judge.verdict(one) for one in given if one != SAME] or [None, None], [])
             for line, (*replies, given) in found if line[3]]
    fresh = [report.Asked(line[0], line[1], [one[0] for one in replies], [float(one[1]) for one in replies],
                          [judge.verdict(one) for one in given], [one[2] for one in replies])
             for line, (*replies, given) in found if not line[3]]
    failed = False
    raised = [[(line[1], given[at][3]) for line, given in found if given[at][3]] for at in range(len(names))]
    if fresh:
        number = held()["seed"] if chosen == "held" else int(seed) if seed else max(seeds()) + 1
        used = "used before, so no measure of a change made with it in sight" if number in seeds() else \
            "not used before; add it to solving/seeds.txt"
        print("%d equations of the set %s, seed %d (%s)" % (len(fresh), chosen, number, used))
        print("\n".join(report.figures(fresh, names)))
        print("\n" + report.mended(rows(MENDED), steps()))
    if saved:
        marks = [line[2] for line, _ in found if line[3]]
        differences = [_difference(*one.replies) for one in saved]
        print("\n".join(report.changes(saved, differences, marks)))
        failed = any(mark in TRUE and report.is_lost(*one.replies) for one, mark in zip(saved, marks))
    for name, those in zip(names, raised):
        print("\n".join(report.unforeseen(name, those)))
    if write and saved:
        _rewritten(saved, marks)
    if chosen == "held":
        unasked = report.is_not_asked(fresh, 0)
        if unasked:
            print("the bridge has no method by the names solving/ask.py has for it, so nothing is held")
        failed = unasked or _over(fresh) or bool(raised[0]) or failed
    sys.exit(1 if failed else 0)


def _difference(before, after):
    return "" if before == after else cases.difference(before, after)


def _over(fresh):
    """Says which figure is not the one held.txt gives; whether any is past it.
    A request stopped for time is in none, as that turns on the machine."""
    verdicts, declines = [one.verdicts[0] for one in fresh], [one.declines[0] for one in fresh]
    counts = {"refused": sum(one.kind == "refused" and one.why[0] != ask.LATE for one in verdicts),
              "false": sum(one.kind == "false" for one in verdicts), "narrow": sum(bool(one.narrow) for one in verdicts),
              "declined": sum(why not in (ask.FINDS, ask.LATE) for why in declines),
              "lines": report.lines(root)}
    said, past = report.over(counts, held())
    print("\n".join(said))
    return past


def _rewritten(saved, marks):
    """Puts the replies now in saved.txt, and the mark of each that was judged.
    A reply stopped for time is not put there."""
    with open(SAVED, encoding="utf-8") as handle:
        lines = [line for line in handle if line.startswith("#")]
    for one, mark in zip(saved, marks):
        now, verdict = one.replies[1], one.verdicts[1]
        if now == "! " + ask.LATE:
            now = one.replies[0]
        elif verdict:
            none = cases.none(now)
            mark = {"false": "false", "right": (mark if mark in TRUE else "none") if none else "",
                    "unjudged": mark if none else ""}.get(verdict.kind, "")
        lines.append("\t".join([mark, one.question, now]) + "\n")
    with open(SAVED, "w", encoding="utf-8") as handle:
        handle.writelines(lines)


def _seed_and_count(chosen, seed, count):
    if chosen.startswith("held-"):
        of = chosen.removeprefix("held-")
        return held()[of + "-seed"], held()[of + "-count"]
    return int(seed) if seed else max(seeds()) + 1, int(count)


def draw_systems(chosen, seed, count, out):
    if chosen.endswith("templates"):
        found = systems.in_places()
    else:
        by = {"curves": curves, "families": wide, "matrices": matrices}.get(chosen.removeprefix("held-"), systems)
        found = by.drawn(*_seed_and_count(chosen, seed, count))
    several.draw([*found, *(curves.DIVIDED if chosen == "held-curves" else ())], out)


def ask_systems(tree, questions, out, index):
    sys.path[0] = tree
    several.asked(questions, out, index)


def report_systems(chosen, seed, questions, _, verdicts, *trees):
    if chosen.endswith("templates"):
        of = "in each place"
    else:
        number, _ = _seed_and_count(chosen, seed, 0)
        of = "seed %d%s" % (number, " (used before)" if number in seeds() else "")
    print("%d systems, %s" % (len(rows(questions)), of))
    counts = several.reported(questions, verdicts, chosen.removeprefix("held-"), *trees)
    if chosen.startswith("held-"):
        told, past = report.over(counts, held())
        print("\n".join(told))
        sys.exit(1 if past else 0)


if __name__ == "__main__":
    {"draw": draw, "ask": asked, "judge": judged, "report": reported, "draw-systems": draw_systems, "ask-systems": ask_systems,
     "judge-systems": several.judged, "report-systems": report_systems}[part](*arguments)
