"""Runs the engine trial and prints its report: `make engine-trial`.

Builds Trial/EngineTrial.xcodeproj in Release for the device the environment
names, installs it, launches it, and prints each reading the app gave beside
its mark in docs/adr/log-0003.md. DEVICE is the name or identifier of a
simulator or a paired iPhone; TEAM is the identifier of the team to sign
with, which a phone needs and a simulator does not. Both are read from the
environment, where make puts a setting given on its command line.

Each part is printed as it is taken, so one launch that fails costs its own
readings and no others. It exits non-zero when a reading is missing or an
answer is wrong, and lists them last.

A simulator runs on the Mac's processor, so its figures are not readings of
the trial, and its report judges no mark.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine_cancel_report  # noqa: E402
import engine_device  # noqa: E402
import engine_report  # noqa: E402

REQUESTS = 27
# The request of the 27 that fills a table of SymPy's the first time, and how
# far through its cold time it is cancelled.
FILLS_A_TABLE = "integrate e^(-x^2) over the line"
FIRST_USE_POINTS = (0.3, 0.45, 0.6, 0.75)
# Launches that give nothing, one after another, before the rest are given up.
GIVE_UP_AFTER = 3


def say(lines):
    print("\n".join(lines), end="\n\n", flush=True)


def pick(found, key):
    return next((record for record in found if key in record), None)


class Trial:
    """The launches made, and what they left missing or wrong."""

    def __init__(self, device, app, names):
        self.device, self.app, self.names = device, app, names
        self.launches, self.silent, self.given_up = 0, 0, None
        self.readies, self.missing, self.wrong = [], [], []
        self.times, self.slowest, self.recordings = {}, None, []

    def launch(self, arguments, timeout):
        """The records of one launch, and why any of them are missing."""
        self.launches += 1
        if self.given_up:
            return [], "not tried, as %s" % self.given_up
        found, problem = engine_device.launch(self.device, arguments, timeout)
        self.silent = 0 if found else self.silent + 1
        self.recordings += [record for record in found if "recordedFirst" in record]
        if problem == engine_device.STAYED_LOCKED:
            self.given_up = problem
        elif self.silent == GIVE_UP_AFTER:
            self.given_up = "the %d launches before gave nothing" % GIVE_UP_AFTER
        ready = pick(found, "fromLaunch")
        if ready:
            if not self.readies:
                say(engine_report.conditions_report(ready, self.app))
            if not ready["release"]:
                raise engine_device.Failure("the app is not a Release build")
            self.readies.append(ready)
        return found, problem or "its record did not come"

    def cold(self):
        """A request is cold only as the first of its process, so each has a
        launch of its own."""
        times, first, last = [], None, None
        for index, name in enumerate(self.names):
            found, problem = self.launch(["cold", str(index)], 120)
            if index == 0:
                print("Cold, milliseconds for each request as the first of a launch of its own:", flush=True)
            first, last = first or pick(found, "fromLaunch"), pick(found, "ended")
            record = pick(found, "cold")
            if record is None or record["name"] != name:
                self.missing.append("cold, %s: %s" % (name, problem))
                print("  missing  %s" % name, flush=True)
                continue
            times.append(record["cold"])
            self.times[name] = record["cold"]
            print(engine_report.cold_line(record), flush=True)
            if not record["correct"]:
                self.wrong.append("cold, %s" % name)
        say((["Cold: " + engine_report.milliseconds(times)] if times else []) + [engine_report.thermal(first, last)])

    def warm(self):
        found, problem = self.launch(["warm"], 900)
        warm = [record for record in found if "cleared" in record]
        came = {record["name"] for record in warm}
        self.missing += ["warm, %s: %s" % (name, problem) for name in self.names if name not in came]
        self.wrong += ["warm, %s" % record["name"] for record in warm if not record["correct"]]
        thermal = engine_report.thermal(pick(found, "fromLaunch"), pick(found, "ended"))
        if self.readies:
            say([*engine_report.warm_report(self.readies[0], warm, len(self.names), not self.wrong), thermal])
        written, sampling = pick(found, "writtenFirst"), pick(found, "evaluated")
        if written and sampling:
            say([*engine_report.sampling_report(written, sampling), thermal])
            if not engine_report.sample_is_right(sampling):
                self.wrong.append("the points of sin(a*x)")
        else:
            self.missing.append("the points of sin(a*x): %s" % problem)
        bytecode = pick(found, "modules")
        if bytecode:
            say(engine_report.bytecode_report(bytecode))
        else:
            self.missing.append("how many modules have bytecode: %s" % problem)
        if warm:
            self.slowest = max(warm, key=lambda record: record["cleared"])["name"]
        memory = [record for record in found if "footprint" in record]
        if len(memory) == 2:
            say(engine_report.memory_report(*memory))
        else:
            self.missing.append("memory: %s" % problem)

    def first_use(self):
        """Cancels a request that fills a table as the first of its process,
        at several points of its time, each in a launch of its own."""
        found, first, last = [], None, None
        whole = self.times.get(FILLS_A_TABLE)
        for point in FIRST_USE_POINTS:
            if whole is None:
                self.missing.append("a first-use cancel: its request has no cold time")
                continue
            launched, problem = self.launch(
                ["first", str(self.names.index(FILLS_A_TABLE)), str(round(whole * point * 1e6)),
                 str(REQUESTS + 1)], 120)
            first, last = first or pick(launched, "fromLaunch"), pick(launched, "ended")
            record = pick(launched, "firstUse")
            if record:
                found.append((point, record))
            else:
                self.missing.append("a first-use cancel: %s" % problem)
            if record and not record["right"]:
                self.wrong.append("a request after a first-use cancel")
        if found and not any(record["firstUse"] for _, record in found):
            self.missing.append("a first-use cancel: the request ended before each")
        if found:
            say([*engine_cancel_report.first_use_report(FILLS_A_TABLE, found), engine_report.thermal(first, last)])

    def cancel(self):
        if self.slowest is None:
            self.missing.append("the cancels: they need the slowest request of the warm runs")
            return
        found, problem = self.launch(["cancel", str(self.names.index(self.slowest))], 600)
        after = {record["name"]: record for record in found if "cold" in record}
        whole = pick(found, "ended") is not None and list(after) == self.names
        if not whole:
            self.missing.append("some of the cancels: %s" % problem)
        if self.readies:
            say([*engine_cancel_report.cancel_report(self.readies[0], self.slowest, found, whole, not self.wrong),
                 engine_report.thermal(pick(found, "fromLaunch"), pick(found, "ended"))])
        if not engine_cancel_report.sound(found):
            self.wrong.append("a request after a cancel")

    def finish(self):
        if self.recordings:
            say(engine_cancel_report.recording_report(self.recordings))
        if self.readies:
            say(engine_report.ready_report(self.readies[0], self.readies, self.launches, not self.wrong))
        for title, entries in (("Missing:", self.missing), ("WRONG:", self.wrong)):
            if entries:
                say([title] + ["  " + entry for entry in entries])
        if self.missing or self.wrong:
            raise engine_device.Failure("%d readings are missing and %d answers are wrong"
                                        % (len(self.missing), len(self.wrong)))


def main():
    with open("fixtures/trial.json", encoding="utf-8") as handle:
        names = [request["name"] for request in json.load(handle)["requests"]]
    if len(names) != REQUESTS:
        raise engine_device.Failure("fixtures/trial.json holds %d requests, and the log lists %d"
                                    % (len(names), REQUESTS))
    device = engine_device.find(os.environ.get("DEVICE"), os.environ.get("TEAM"))
    app = engine_device.build(device)
    device.open()
    try:
        device.install(app)
        trial = Trial(device, app, names)
        trial.cold()
        trial.warm()
        trial.first_use()
        trial.cancel()
        trial.finish()
    finally:
        device.close()


if __name__ == "__main__":
    try:
        main()
    except engine_device.Failure as error:
        sys.exit("engine_trial: %s" % error)
