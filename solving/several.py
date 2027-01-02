"""The parts of a run that asks for several unknowns together (systems.py, curves.py and wide.py) or for a matrix (matrices.py),
each started as run.py's own are:

    draw-systems <set> <seed> <count> <questions>    what is to be asked, a line each
    ask-systems <tree> <questions> <replies> <index>
    judge-systems <questions> <verdicts> <index> <replies>...
    report-systems <set> <seed> <questions> <write> <verdicts> <tree>=<replies>...

A line of questions is a kind, a structure and what is asked for, each in JSON, apart by tabs, one of replies a reply as the bridge
gave it and its seconds, and one of verdicts a verdict in JSON for each bridge.
"""

import json
import os
import signal
from collections import Counter

from . import ask, curves, judge, matrices, meets, ranks, systems, tables, text, wide

# The processor's seconds one request is given, and one verdict.
LIMIT, JUDGED = 10, 60
SHARES, MOST = systems.SHARES, 20


def _rows(path):
    with open(path, encoding="utf-8") as handle:
        return [line.rstrip("\n").split("\t") for line in handle]


def _write(path, lines):
    with open(path, "w", encoding="utf-8") as handle:
        for line in lines:
            handle.write("\t".join(line) + "\n")
            handle.flush()


def _share(path, index):
    return [(kind, json.loads(asked), json.loads(unknowns)) for kind, asked, unknowns in _rows(path)[int(index)::SHARES]]


def draw(those, out):
    _write(out, ([kind, json.dumps(asked), json.dumps(unknowns)] for kind, asked, unknowns in those))


def asked(questions, out, index):
    of = [(asked, unknowns) for _, asked, unknowns in _share(questions, index)]
    _write(out, ([reply, "%.3f" % seconds] for reply, seconds in ask.of_systems(of, LIMIT)))


def verdict(kind, asked, unknowns, reply):
    if reply in (ask.LATE, ask.CRASHED):
        return ranks.Verdict("refused" if reply == ask.LATE else "false", reply)
    late = ranks.Verdict("unjudged", "out of time")
    is_of_numbers = "matrix" not in str([asked, unknowns])
    by = meets if is_of_numbers and (kind == matrices.NOT_LINEAR or kind in dict(curves.KINDS + wide.KINDS)) else tables
    return judge.within(JUDGED, lambda: by.judged(asked, unknowns, json.loads(reply)), late)


def judged(questions, out, index, *replies):
    signal.signal(signal.SIGPROF, judge.stop)
    _write(out, ([json.dumps(verdict(kind, asked, unknowns, given[0])) for given in every]
                 for (kind, asked, unknowns), *every in zip(_share(questions, index), *map(_rows, replies))))


def reported(questions, verdicts, of_what, *trees):
    """Prints what was found of each bridge, and returns the counts of the last: refused, but for those that are said
    not to be solved and are not to be, and false, each by the name solving/held.txt has for it."""
    of = _rows(questions)
    every = _gathered(verdicts, len(of))
    for at, pair in enumerate(trees):
        name, path = pair.split("=")
        found = [(kind, json.loads(asked), json.loads(unknowns), *reply, ranks.Verdict(*json.loads(told[at])))
                 for (kind, asked, unknowns), reply, told in zip(of, _gathered(path, len(of)), every)]
        print("\n%s" % os.path.basename(name) if len(trees) > 1 else "")
        print("\n".join(table(found)))
        # That there is no end of them is right, and where they are asked for as families it lists none.
        counts = {of_what + "-refused": sum(one[-1].kind == "refused" and one[-1].why != ask.LATE and not _is_not_to_be(one)
                                         or of_what == "families" and "no end" in one[-1].sizes for one in found),
                  of_what + "-false": sum(one[-1].kind == "false" for one in found)}
    return counts


def _gathered(path, count):
    shares = [_rows("%s.%d" % (path, index)) for index in range(SHARES)]
    return [shares[number % SHARES][number // SHARES] for number in range(count)]


def _is_not_to_be(one):
    return {**matrices.SAID, curves.NOT_READ: "cannot-solve"}.get(one[0]) == one[-1].why


def table(found):
    """The figures of one bridge: each a kind, a structure, the unknowns, the reply, its seconds and the verdict."""
    yield "%-24s %6s %6s %6s %6s %8s %6s %8s" % ("kind", "asked", "whole", "others", "refused", "late", "false", "unjudged")
    for kind in [*dict(systems.KINDS + matrices.KINDS), *systems.PLACES, *dict(curves.KINDS), *dict(wide.KINDS), "all"]:
        those = [one[-1] for one in found if kind in (one[0], "all")]
        if those:
            told = Counter("late" if one.why == ask.LATE else one.kind for one in those)
            others = sum(one.kind == "right" and one.others for one in those)
            yield "%-24s %6d %6d %6d %6d %8d %6d %8d" % (
                kind, len(those), told["right"] - others, others, told["refused"], told["late"], told["false"], told["unjudged"])
    why = Counter(one[-1].why for one in found if one[-1].kind == "refused")
    yield "refused: " + ", ".join("%s %d" % each for each in sorted(why.items()))
    sizes = Counter(size for one in found if one[-1].kind == "right" for size in one[-1].sizes)
    yield "right answers by how many solutions there are, at numbers for the letters: " + ", ".join(
        "%s in %d" % (size, sizes[size]) for size in sorted(sizes, key=lambda size: (isinstance(size, str), size)))
    yield "cases of right answers that no numbers tried met: %d" % sum(one[-1].unmet for one in found)
    seconds = sorted(float(one[4]) for one in found)
    yield "seconds: half in %.3f, nine in ten in %.3f, the longest %.3f" % (
        seconds[len(seconds) // 2], seconds[len(seconds) * 9 // 10], seconds[-1])
    wrong = [one for one in found if one[-1].kind in ("false", "unjudged")]
    for kind, asked, unknowns, reply, _, told in wrong[:MOST]:
        yield "%s: %s\n  %s ; %s\n  %s" % (told.kind, told.why, said(asked), " ".join(map(str, unknowns)), reply)


def said(part):
    """The text of a structure, a system one row after another."""
    if part[0] == "system":
        return ", ".join(map(said, part[1:]))
    return "%s = %s" % tuple(json.dumps(side) if "matrix" in str(side) else text.write(side) for side in part[1:])
