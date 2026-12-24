"""Follows a run of the tests of touch, and stops one that has stalled.

usage: touch_watch.py <output> <process> <seconds> <ended> <script>

<output> is the file xcodebuild, whose process id is <process>, writes all it
says to. From it this prints when each test begins and ends, and each failure
as it comes. When no test has begun or ended for <seconds>, counted from the
start at first, it says so and where, prints the last lines of the output,
which are the steps the test took, and stops xcodebuild. It follows until the
file <ended> is there, which scripts/test_engine.sh makes once xcodebuild has
gone, or until that script, whose process id is <script>, is gone.

It exits 0 when the run did not stall, 3 when it did, and 4 when it did after
a test had failed, as that run is not one to try again.
"""

import os
import re
import signal
import sys
import time

BEGAN = re.compile(r"Test Case '-\[\S+ (\w+)\]' started\.")
ENDED = re.compile(r"Test Case '-\[\S+ (\w+)\]' (\w+) \(([\d.]+) seconds\)\.")
FAILURE = re.compile(r".*: error: -\[\S+ \w+\] : ")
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

    def read(self, line):
        self.last = (self.last + [line])[-LINES:]
        if began := BEGAN.match(line):
            self.at("%s had begun and not ended" % began[1])
            say("%s began" % began[1])
        elif ended := ENDED.match(line):
            self.at("%s had ended and no other had begun" % ended[1])
            say("%s %s after %.1f s" % (ended[1], ended[2], float(ended[3])))
            self.failed = self.failed or ended[2] == "failed"
        elif FAILURE.match(line):
            self.failed = True
            say(line)

    def at(self, place):
        self.place = place
        self.moved = time.monotonic()


def send(process, number):
    try:
        os.kill(process, number)
    except ProcessLookupError:
        pass


def follow(output, process, seconds, ended, script):
    run, rest, stopped = Run(), "", None
    while True:
        # Asked before the output is read, so all of it has been when this ends.
        over = os.path.exists(ended) or os.getppid() != script
        rest += output.read()
        *lines, rest = rest.split("\n")
        for line in lines:
            run.read(line)
        if over:
            return 0 if stopped is None else 4 if run.failed else 3
        now = time.monotonic()
        if stopped is None and now - run.moved >= seconds:
            stopped = now
            say("the tests stalled: no test has begun or ended for %d s, and %s. The last lines of the run:"
                % (seconds, run.place), sys.stderr)
            for line in run.last:
                print(line, file=sys.stderr, flush=True)
            send(process, signal.SIGTERM)
        elif stopped is not None and now - stopped >= min(GRACE, seconds):
            send(process, signal.SIGKILL)
        time.sleep(0.2)


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8", errors="replace", newline="\n") as output:
        sys.exit(follow(output, int(sys.argv[2]), float(sys.argv[3]), sys.argv[4], int(sys.argv[5])))
