"""Reads the signposted intervals a debug build of the app wrote to its log:
`make phone-readings LOG=<file>`, which is no check.

A debug build writes each interval as it ends (Sources/Intervals), as
`interval <name> <milliseconds> ms`, the milliseconds with three decimals. An
app started with its console kept leaves those lines in a file, on a phone
too, where Instruments is not needed for them:

    xcrun devicectl device process launch --console \\
        --environment-variables '{"OS_ACTIVITY_DT_MODE":"enable"}' com.mattogrady.operand > <file>

and in a simulator `SIMCTL_CHILD_OS_ACTIVITY_DT_MODE=enable xcrun simctl
launch --console-pty <simulator> com.mattogrady.operand > <file>` does the
same. A line counts when it ends in that form, after the start of the line or
white space, whatever the system put before it, and with a carriage return
after it or not; every other line is passed over. A log in JSON is not read.

For each name, in the order they first come, it prints how many there were,
their median, their 95th percentile and the longest, in milliseconds. The
95th percentile is the least reading that 95 in 100 of them do not exceed, so
of fewer than 20 it is the longest.

For the launch it says which of `First frame` and `Engine ready` ended first,
by the order of their lines, and how long each took. A log with one of the
two missing, or with more than one of either, as of two launches, says so
instead.

It fails on a log with no such line, as a release build's is, and on one it
cannot read.
"""

import re
import statistics
import sys

NAME = "phone_readings"
LINE = re.compile(r"(?:^|\s)interval (\S(?:.*\S)?) (\d+\.\d{3}) ms$")
FIRST, READY = "First frame", "Engine ready"


def read(text):
    """Each interval in <text>, in order, as (name, milliseconds)."""
    found = []
    for line in text.split("\n"):
        match = LINE.search(line.rstrip("\r"))
        if match:
            found.append((match.group(1), float(match.group(2))))
    return found


def percentile(ordered, part):
    """The least of <ordered> that <part> in 100 of them do not exceed."""
    return ordered[max(0, -(-part * len(ordered) // 100) - 1)]


def launch(found):
    """What the log says of its launch, as one line."""
    order = [name for name, _ in found if name in (FIRST, READY)]
    counts = (order.count(FIRST), order.count(READY))
    if 0 in counts:
        missing = " or ".join("`%s`" % name for name, count in zip((FIRST, READY), counts) if count == 0)
        return "The launch is not read: the log holds no %s." % missing
    if counts != (1, 1):
        return ("The launch is not read: the log holds %d of `%s` and %d of `%s`, and a launch has one of each."
                % (counts[0], FIRST, counts[1], READY))
    took = dict(found)
    return "At launch `%s` ended before `%s` did: `%s` took %.3f ms and `%s` %.3f ms." % (
        order[0], order[1], FIRST, took[FIRST], READY, took[READY])


def report(found):
    """The figures of the intervals <found>, as lines."""
    times = {}
    for name, milliseconds in found:
        times.setdefault(name, []).append(milliseconds)
    width = max(len(name) for name in times)
    yield "%-*s %6s %10s %10s %10s" % (width, "", "count", "median", "95th", "longest")
    for name, readings in times.items():
        ordered = sorted(readings)
        yield "%-*s %6d %10.3f %10.3f %10.3f" % (
            width, name, len(ordered), statistics.median(ordered), percentile(ordered, 95), ordered[-1])
    yield launch(found)


def main(arguments):
    if len(arguments) != 1 or not arguments[0]:
        sys.exit("%s: name the log to read, as `make phone-readings LOG=<file>`" % NAME)
    path = arguments[0]
    try:
        with open(path, encoding="utf-8", errors="replace", newline="") as handle:
            text = handle.read()
    except OSError as error:
        sys.exit("%s: cannot read %s: %s" % (NAME, path, error.strerror))
    found = read(text)
    if not found:
        sys.exit("%s: %s holds no line that ends `interval <name> <milliseconds> ms`, in %d lines. A debug build "
                 "writes them, to the console of an app started with OS_ACTIVITY_DT_MODE set to enable; a "
                 "release build writes none." % (NAME, path, len(text.splitlines())))
    print("%s: %d interval%s in %s, in milliseconds" % (NAME, len(found), "" if len(found) == 1 else "s", path))
    print("\n".join(report(found)))


if __name__ == "__main__":
    main(sys.argv[1:])
