"""Follows a run of the tests of touch, and stops one that has stalled.

usage: touch_watch.py <output> <process> <seconds> <ended> <script> <simulator>

<output> is the file xcodebuild, whose process id is <process>, writes all it
says to. From it this prints when each test begins and ends, and each failure
and each touch that was waited for (`Screen.expectTouch`) as it comes. When no
test has begun, taken a step or ended for <seconds>, counted from the start at
first, it says so and where, prints the last lines of the output, which are the
steps the test took, and stops xcodebuild. It follows until the
file <ended> is there, which scripts/test_engine.sh makes once xcodebuild has
gone, or until that script, whose process id is <script>, is gone.

When the simulator could not end the app in a test's tear-down, this prints what
there is to see of the app while it is so: whether its process is there still and
in what state, where its threads are if it runs, and what the simulator logged of
its end. XCTest then says nothing more: after 10 such failures on GitHub's
machine it was silent until it was stopped, 8 times for 300 s. All that is left
of the test is to remove a folder, so the run has stalled after `HUNG` seconds
there, if that is less than <seconds>.

It exits 0 when the run did not stall, 3 when it did, and 4 when it did after
a test had failed, as that run is not one to try again. A test is not taken to
have failed when all that did is that the simulator could not end the app, before
the test's first step or in its tear-down.
"""

import os
import re
import signal
import subprocess
import sys
import time

BEGAN = re.compile(r"Test Case '-\[\S+ (\w+)\]' started\.")
ENDED = re.compile(r"Test Case '-\[\S+ (\w+)\]' (\w+) \(([\d.]+) seconds\)\.")
FAILURE = re.compile(r".*: error: -\[\S+ \w+\] : (.*)")
# A step, and one of the test itself, not inside another, which is further in.
ANY_STEP = re.compile(r"    t = +[\d.]+s ")
STEP = re.compile(ANY_STEP.pattern + r"(\S.*)")
SET_UP = re.compile(r"(Start Test at|Open) .*|Set Up")
UNENDED = re.compile(r"Failed to terminate (?:[\w.]+:(\d+))?.*")
HUNG = float(os.environ.get("OPERAND_HUNG_SECONDS", 60))
# How many of the last lines are printed, and at most how many seconds
# xcodebuild has to end once it is told to, before it is made to.
LINES = 12
GRACE = 20


def say(text, stream=sys.stdout):
    print("test_engine: " + text, file=stream, flush=True)


class Run:
    def __init__(self):
        self.place = "no test had begun"
        self.moved = time.monotonic()
        self.failed = False
        self.last = []
        # Of the test that is running: whether it has taken a step of its own,
        # that is not its set-up, and whether that is the last thing it did; and
        # whether all that failed in it is that the app could not be ended.
        self.stepped = self.stepping = self.unended = False
        # Whether it is in its tear-down, and the app's process if it could not
        # be ended there.
        self.tearing, self.held = False, None

    def read(self, line):
        self.last = (self.last + [line])[-LINES:]
        if ANY_STEP.match(line):
            self.moved = time.monotonic()
        if began := BEGAN.match(line):
            self.at("%s had begun and not ended" % began[1])
            self.stepped = self.stepping = self.unended = False
            self.tearing, self.held = False, None
            say("%s began" % began[1])
        elif ended := ENDED.match(line):
            self.at("%s had ended and no other had begun" % ended[1])
            say("%s %s after %.1f s" % (ended[1], ended[2], float(ended[3])))
            self.held = None
            self.failed = self.failed or (ended[2] == "failed" and not self.unended)
        elif step := STEP.match(line):
            if step[1] == "Tear Down":
                self.stepping, self.tearing = False, True
            elif self.stepped or not SET_UP.fullmatch(step[1]):
                self.stepped = self.stepping = True
        elif failure := FAILURE.match(line):
            unended = UNENDED.fullmatch(failure[1])
            if unended and not self.stepping:
                self.unended = True
                self.held = unended[1] if self.tearing else None
            else:
                self.failed = True
            say(line)
        elif line.startswith("A touch was waited for: "):
            say(line)

    def at(self, place):
        self.place = place
        self.moved = time.monotonic()


def send(process, number):
    try:
        os.kill(process, number)
    except ProcessLookupError:
        pass


def show(what, *command, last=None):
    """Prints what `command` says, or its last lines, under the title `what`."""
    say(what, sys.stderr)
    try:
        said = subprocess.run(command, capture_output=True, text=True, errors="replace", timeout=60).stdout.splitlines()
    except (OSError, subprocess.TimeoutExpired):
        said = ["it was not to be had"]
    for line in said[-last:] if last else said:
        print("  " + line.strip()[:240], file=sys.stderr, flush=True)
    return said


def look(app, simulator):
    """Prints what there is to see of `app`, the process that could not be ended."""
    listed = show("the app that could not be ended is process %s. It is listed so, if it is there still:" % app,
                  "ps", "-o", "pid,stat,wchan,etime,time", "-p", app)
    if len(listed) > 1 and not set(listed[1].split()[1]) & set("EZ"):
        show("where its threads are:", "sh", "-c", "sample \"$0\" 1 -file /dev/stdout | sed -n '/^Call graph/,$p' | head -40", app)
    show("what the simulator last logged of its end:", "xcrun", "simctl", "spawn", simulator, "log", "show", "--last", "4m",
         "--style", "compact", "--info", "--predicate",
         'eventMessage CONTAINS "%s" AND process IN {"SpringBoard", "runningboardd", "testmanagerd"}'
         ' AND NOT eventMessage CONTAINS "will be created" AND (eventMessage CONTAINS "exited" OR eventMessage CONTAINS "pending exit" OR eventMessage CONTAINS[c] "terminat")'
         % app, last=16)


def follow(output, process, seconds, ended, script, simulator):
    run, rest, stopped, seen = Run(), "", None, None
    while True:
        # Asked before the output is read, so all of it has been when this ends.
        over = os.path.exists(ended) or os.getppid() != script
        rest += output.read()
        *lines, rest = rest.split("\n")
        for line in lines:
            run.read(line)
        if over:
            return 0 if stopped is None else 4 if run.failed else 3
        if run.held and run.held != seen:
            seen = run.held
            look(seen, simulator)
            continue
        now = time.monotonic()
        limit = min(seconds, HUNG) if run.held else seconds
        if stopped is None and now - run.moved >= limit:
            stopped = now
            say("the tests stalled: no test has begun, taken a step or ended for %d s, and %s. The last lines of the run:"
                % (limit, run.place), sys.stderr)
            for line in run.last:
                print(line, file=sys.stderr, flush=True)
            send(process, signal.SIGTERM)
        elif stopped is not None and now - stopped >= min(GRACE, seconds):
            send(process, signal.SIGKILL)
        time.sleep(0.2)


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8", errors="replace", newline="\n") as output:
        sys.exit(follow(output, int(sys.argv[2]), float(sys.argv[3]), sys.argv[4], int(sys.argv[5]), sys.argv[6]))
