"""The engine trial's report: the readings scripts/engine_trial.py took, each
part beside its mark in docs/adr/log-0003.md, as lines of text.
"""

import os
import statistics

READY_MARK = 3.0
MEDIAN_MARK = 0.1
SLOWEST_MARK = 2.0
SAMPLE_ERROR = 1e-9
THERMAL = ("nominal", "fair", "SERIOUS", "CRITICAL")


def size(folder):
    return sum(os.path.getsize(os.path.join(at, name)) for at, _, names in os.walk(folder) for name in names
               if not os.path.islink(os.path.join(at, name)))


def mark(passed, conditions, whole, right):
    """<whole> is whether every reading the mark is judged on was taken, and
    <right> whether every answer given so far was right: a fast wrong answer
    meets no mark."""
    if conditions["simulator"]:
        return "not judged: a simulator"
    if not whole:
        return "not judged: a reading is missing"
    if not right:
        return "MISSES IT: an answer is wrong"
    return "meets it" if passed else "MISSES IT"


def thermal(start, end):
    """The thermal state around a part, from the ready record of its first
    launch and the last record of its last."""
    return "  thermal state: %s at its start, %s at its end" % (
        THERMAL[start["thermalState"]] if start else "not read", THERMAL[end["ended"]] if end else "not read")


def milliseconds(times):
    return "median %.1f ms, slowest %.1f ms" % (statistics.median(times) * 1e3, max(times) * 1e3)


def conditions_report(conditions, app):
    yield "Engine trial on %s%s, iOS %s, in a Release build" % (
        "a simulator of " if conditions["simulator"] else "", conditions["device"],
        conditions["system"].removeprefix("Version "))
    yield "CPython %s, SymPy %s, mpmath %s" % (
        conditions["python"].split()[0], conditions["sympy"], conditions["mpmath"])
    yield "Low power mode %s" % ("ON" if conditions["lowPower"] else "off")
    if conditions["simulator"]:
        yield "A simulator's figures are the Mac's, not readings of the trial."
    parts = [size(os.path.join(app, part)) / 1e6 for part in ("Frameworks", "python")]
    yield "The engine is %.1f MB of the %.1f MB app as built: %.1f MB of frameworks, %.1f MB of Python" % (
        sum(parts), size(app) / 1e6, parts[0], parts[1])


def cold_line(record):
    return "%9.1f  %s%s" % (record["cold"] * 1e3, record["name"],
                            "" if record["correct"] else "\n           WRONG: %s" % record["answer"])


def ready_report(conditions, readies, launches, right):
    times = [ready["fromLaunch"] for ready in readies]
    signposts = [ready["signpost"] for ready in readies]
    yield "Launch to engine ready, over %d of %d launches, from the start of the process:" % (len(readies), launches)
    yield "  median %.2f s, slowest %.2f s; the first after the install %.2f s" % (
        statistics.median(times), max(times), times[0])
    yield "  mark: 3 s or less, judged on the slowest: %s" % mark(
        max(times) <= READY_MARK, conditions, len(readies) == launches, right)
    yield "  the `Engine ready` signpost interval alone: median %.2f s, slowest %.2f s" % (
        statistics.median(signposts), max(signposts))


def warm_report(conditions, warm, listed, right):
    """<warm> holds the records that came, of <listed> requests; <right> is
    whether every answer before them was right."""
    yield "Warm, milliseconds for each request, from its tree to SymPy's result:"
    yield "  warm: the median of ten runs with the caches emptied before each; the marks are judged on it"
    yield "  kept: the median of ten runs that may look up what SymPy remembers of the run before"
    yield "%9s %9s" % ("warm", "kept")
    for record in warm:
        yield "%9.1f %9.3f  %s" % (record["cleared"] * 1e3, record["kept"] * 1e3, record["name"])
        if not record["correct"]:
            yield "                     WRONG: %s" % record["answer"]
    if not warm:
        return
    count = sum(record["correct"] for record in warm)
    times = [record["cleared"] for record in warm]
    yield "%d of %d right, in every run" % (count, len(warm))
    yield "Warm: %s, to %s" % (milliseconds(times), max(warm, key=lambda record: record["cleared"])["name"])
    yield "Kept: " + milliseconds([record["kept"] for record in warm])
    right, whole = right and count == len(warm), len(warm) == listed
    yield "  mark: warm median 100 ms or less: %s" % mark(
        statistics.median(times) <= MEDIAN_MARK, conditions, whole, right)
    yield "  mark: warm slowest 2 s or less: %s" % mark(max(times) <= SLOWEST_MARK, conditions, whole, right)


def sampling_report(written, sampling):
    yield "1,000 points of sin(a*x), warm, as doubles in Swift; the median of ten values of a:"
    yield "  %6.2f ms calling the function SymPy's lambdify wrote. Writing it is not in that:" % (
        sampling["compiled"] * 1e3)
    yield "  %6.2f ms to write it the first time, %.2f ms after, the median of ten with the caches emptied;" % (
        written["writtenFirst"] * 1e3, written["writtenLater"] * 1e3)
    yield "            it is written once for a tree, and not again when only a changes"
    yield "  %6.2f ms having SymPy evaluate the tree at each point, with nothing left out" % (
        sampling["evaluated"] * 1e3)
    yield "  no point is further than %.0e from the native sine%s" % (
        sampling["error"], "" if sample_is_right(sampling) else ": WRONG")
    yield "  ADR 0006 names 4 ms for this. Which figure it is held to is not decided here."


def sample_is_right(sampling):
    return sampling["error"] < SAMPLE_ERROR


def bytecode_report(bytecode):
    yield "Of the %d modules loaded from source files when the engine is ready, %d have bytecode; each launch compiles the rest" % (
        bytecode["modules"], bytecode["compiled"])


def memory_report(idle, after):
    yield "Memory: %.1f MB with the engine loaded and idle for 2 s; %.1f MB after the warm runs, %.1f MB at its peak" % (
        idle["footprint"] / 1e6, after["footprint"] / 1e6, after["peak"] / 1e6)
