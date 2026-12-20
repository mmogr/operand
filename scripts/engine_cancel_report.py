"""The part of the engine trial's report on cancelling; the rest is
scripts/engine_report.py's.
"""

from engine_report import mark

CANCEL_MARK = 0.2


def attempt_line(attempt):
    if attempt["rescued"]:
        outcome = "not stopped in 2 s"
    elif attempt["interrupted"]:
        outcome = "free after %.1f ms" % (attempt["seconds"] * 1e3)
    else:
        outcome = "not stopped: it ended by itself, %.0f ms later" % (attempt["seconds"] * 1e3)
    return "  %-26s %-26s %s" % (attempt["load"], attempt["way"], outcome)


def sound(found):
    """Whether every answer asked for after the cancels was right, in the
    cancel launch or a first-use launch."""
    return all(record["correct"] for record in found if "cold" in record) and all(
        record["right"] == 20 for record in found if "worst" in record and record.get("right") is not None) and all(
        record["right"] for record in found if "firstUse" in record)


def first_use_report(name, found):
    yield "The first request of a process cancelled, then the integral of J0(x) from 0 to infinity, which needs the same table."
    yield "To %s, a launch for each:" % name
    for point, record in found:
        yield "  at %2d%% of its cold time: %s; the integral then %s, in %.1f ms, and %.1f ms asked once more" % (
            round(point * 100),
            "free after %.1f ms" % (record["seconds"] * 1e3) if record["firstUse"] else "it ended before the cancel",
            "right" if record["right"] else "WRONG", record["after"] * 1e3, record["later"] * 1e3)


def cancel_report(conditions, slowest, found, whole, right):
    """<found> holds the records of the cancel launch, <whole> is whether all
    of them came, and <right> whether every answer before them was."""
    attempts = [record for record in found if "way" in record]
    yield "Cancel to engine free: from the cancel to the answer of a request already in line behind the one cancelled,"
    yield "with what the cancelled one changed in SymPy undone in between."
    yield "The slowest request is to %s. Each way, tried once on each load:" % slowest
    for attempt in attempts:
        if attempt["onEngine"]:
            yield attempt_line(attempt)
    yield "The same, on a thread that did not initialise the interpreter:"
    for attempt in attempts:
        if not attempt["onEngine"]:
            yield attempt_line(attempt)
    for cost in (record for record in found if "traced" in record):
        yield "The trace function's cost: %.1f ms for the slowest request with it, %.1f ms without" % (
            cost["traced"] * 1e3, cost["plain"] * 1e3)
    yield "By PyErr_SetInterruptEx, on the engine's thread, 20 cancels that landed, spread over the request, or over the"
    yield "first second of the power:"
    repeated = [record for record in found if "worst" in record]
    for record in repeated:
        yield "  %-26s worst %.1f ms, median %.1f ms, in %d tries" % (
            record["load"], record["worst"] * 1e3, record["median"] * 1e3, record["tries"])
        if record.get("right") is not None:
            yield "  %-26s asked again straight after each: %d of 20 right, median %.1f ms, longest %.1f ms;" % (
                "", record["right"], record["again"] * 1e3, record["againLongest"] * 1e3)
            yield "  %-26s %.1f ms with nothing cancelled and the caches emptied first. Refilling is in no mark" % (
                "", record["uncancelled"] * 1e3)
    after = [record for record in found if "cold" in record]
    yield "All of those in one process, and then each request once more in it: %d of %d right" % (
        sum(record["correct"] for record in after), len(after))
    for record in after:
        if not record["correct"]:
            yield "  WRONG: %s: %s" % (record["name"], record["answer"])
    yield "  mark: 200 ms or less, judged on the worst of 20 in the slowest request: %s" % mark(
        bool(repeated) and repeated[0]["worst"] <= CANCEL_MARK, conditions, whole, right and sound(found))


def recording_report(recordings):
    """From the last record but one of each launch."""
    first = [record["recordedFirst"] for record in recordings]
    again = [record["recordedAgainLongest"] for record in recordings if record["recordedAgain"]]
    yield "Recording what a cancel is undone to: %.1f ms at most as the engine became ready, inside launch to ready," % (
        max(first) * 1e3)
    yield "over %d launches; again after a request that loaded modules, %d times, %.1f ms at most. That holds up the next" % (
        len(recordings), sum(record["recordedAgain"] for record in recordings), max(again, default=0) * 1e3)
    yield "request, and is in no mark."
