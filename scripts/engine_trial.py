"""Runs the engine trial and prints its report: `make engine-trial`.

Builds Trial/EngineTrial.xcodeproj in Release for the device the environment
names, installs it, launches it, and prints each reading the app gave beside
its mark in docs/adr/log-0003.md. DEVICE is the name or identifier of a
simulator or a paired iPhone; TEAM is the identifier of the team to sign
with, which a phone needs and a simulator does not. Both are read from the
environment, where make puts a setting given on its command line.

A simulator runs on the Mac's processor, so its figures are not readings of
the trial, and its report judges no mark.
"""

import os
import statistics
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine_device  # noqa: E402

READY_MARK = 3.0
LAUNCHES = 10


def size(folder):
    return sum(os.path.getsize(os.path.join(at, name)) for at, _, names in os.walk(folder) for name in names
               if not os.path.islink(os.path.join(at, name)))


def mark(passed, conditions):
    if conditions["simulator"]:
        return "not judged: a simulator"
    return "meets it" if passed else "MISSES IT"


def conditions_report(conditions, app):
    if not conditions["release"]:
        raise engine_device.Failure("the app is not a Release build")
    yield "Engine trial on %s%s, iOS %s, in a Release build" % (
        "a simulator of " if conditions["simulator"] else "", conditions["device"],
        conditions["system"].removeprefix("Version "))
    yield "CPython %s, SymPy %s, mpmath %s" % (
        conditions["python"].split()[0], conditions["sympy"], conditions["mpmath"])
    yield "Low power mode %s; thermal state %s" % (
        "ON" if conditions["lowPower"] else "off", ("nominal", "fair", "SERIOUS", "CRITICAL")[conditions["thermalState"]])
    if conditions["simulator"]:
        yield "A simulator's figures are the Mac's, not readings of the trial."
    parts = [size(os.path.join(app, part)) / 1e6 for part in ("Frameworks", "python")]
    yield "The engine is %.1f MB of the %.1f MB app as built: %.1f MB of frameworks, %.1f MB of Python" % (
        sum(parts), size(app) / 1e6, parts[0], parts[1])


def ready_report(launches):
    first, conditions = launches[0][0], launches[0][0]
    times = [launch[0]["fromLaunch"] for launch in launches]
    signposts = [launch[0]["signpost"] for launch in launches]
    yield "Launch to engine ready, over %d launches, from the start of the process:" % len(launches)
    yield "  median %.2f s, slowest %.2f s; the first after the install %.2f s" % (
        statistics.median(times), max(times), first["fromLaunch"])
    yield "  mark: 3 s or less, judged on the slowest: %s" % mark(max(times) <= READY_MARK, conditions)
    yield "  the `Engine ready` signpost interval alone: median %.2f s, slowest %.2f s" % (
        statistics.median(signposts), max(signposts))


def memory_report(launches):
    idle = [launch[1]["footprint"] / 1e6 for launch in launches]
    yield "Memory with the engine loaded and idle for 2 s: median %.1f MB, most %.1f MB" % (
        statistics.median(idle), max(idle))


def main():
    device = engine_device.find(os.environ.get("DEVICE"), os.environ.get("TEAM"))
    app = engine_device.build(device)
    device.open()
    try:
        device.install(app)
        launches = [engine_device.records(device, ["ready"], 120) for _ in range(LAUNCHES)]
    finally:
        device.close()
        print(file=sys.stderr)
    for part in (conditions_report(launches[0][0], app), ready_report(launches), memory_report(launches)):
        print("\n".join(part), end="\n\n")


if __name__ == "__main__":
    try:
        main()
    except engine_device.Failure as error:
        sys.exit("engine_trial: %s" % error)
