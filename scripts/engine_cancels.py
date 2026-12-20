"""Cancels requests in fresh processes and compares every later answer with
the one a process gives that has cancelled nothing. Started by
scripts/engine_cancels.sh, with the folder that holds the code to test, the
folder of SymPy and mpmath, and the command that runs the interpreter.

PROCESSES processes each cancel CANCELS requests, at random points of their
first use, put the state back after each, and then ask for every request. A
smaller number of others put nothing back but the caches SymPy clears itself,
and must give wrong answers: a test that finds none there finds nothing. It
fails when fewer than LANDED cancels came before their request had ended.

What it holds of trial_state.py: with each of these taken out of the putting
back, in turn, 300 processes found later answers that differed, and failed:
dictionaries (398), lists (3), arrays (110), dropped modules (12). With the
contents of closures not put back it passed, and cannot fail: no closure
variable of SymPy or mpmath that a request rebinds can be left half done.
They are rebound whole, or in a closure made for one call, and the lists a
closure holds are appended to an entry at a time.
"""

import collections
import concurrent.futures
import json
import os
import statistics
import subprocess
import sys

PROCESSES = 1000
LANDED = 1000
CONTROLS = 120
CANCELS = 4
AT_ONCE = max(1, (os.cpu_count() or 2) - 2)


def main(folder, engine, command):
    def run(*arguments):
        done = subprocess.run(
            [*command, os.path.join(folder, "engine_cancels_process.py"),
             ":".join([folder, engine + "/sympy", engine + "/mpmath"]), *map(str, arguments)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        lines = done.stdout.decode("utf-8", "replace").splitlines()
        if done.returncode != 0 or not lines:
            sys.exit("engine_cancels: a process ended with status %d:\n%s" % (done.returncode, "\n".join(lines[-12:])))
        return json.loads(lines[-1])

    clean = os.path.join(folder, "clean.json")
    with concurrent.futures.ThreadPoolExecutor(AT_ONCE) as pool:
        requests = run("clean", 0)[2]
        answers = list(pool.map(lambda index: run("clean", index), range(requests)))
        with open(clean, "w", encoding="utf-8") as handle:
            json.dump(answers, handle)
        for answer, _, _, name in answers:
            if answer.startswith("raised"):
                sys.exit("engine_cancels: %s is not answered with nothing cancelled: %s" % (name, answer))
        print("%d requests, each answered in a process of its own" % requests, flush=True)
        controls = list(pool.map(lambda seed: run("control", seed, CANCELS, clean), range(CONTROLS)))
        control, _ = report("With the state left as the cancels left it", controls)
        tested = list(pool.map(lambda seed: run("cancel", seed, CANCELS, clean), range(1000, 1000 + PROCESSES)))
        wrong, landed = report("With the state put back after each", tested)
    if not control:
        sys.exit("engine_cancels: nothing was spoilt with the state left, so this test shows nothing")
    if landed < LANDED:
        sys.exit("engine_cancels: %d cancels landed, and the test asks for %d" % (landed, LANDED))
    if wrong:
        sys.exit("engine_cancels: %d later answers differ" % wrong)


def report(title, processes):
    sent = [one for process in processes for one in process["sent"]]
    landed = [seconds for _, landed, seconds in sent if landed]
    wrong = collections.Counter(tuple(one) for process in processes for one in process["wrong"])
    print("%s: %d processes, %d cancels sent, %d landed; of %d later answers, %d differ" % (
        title, len(processes), len(sent), len(landed), sum(process["asked"] for process in processes),
        sum(wrong.values())))
    print("  after a cancel that landed: median %.1f ms, most %.1f ms" % (
        statistics.median(landed) * 1e3, max(landed) * 1e3))
    for (name, answer, right), count in wrong.most_common(12):
        print("  %d x %s: %.70s, not %.70s" % (count, name, answer, right))
    sys.stdout.flush()
    return sum(wrong.values()), len(landed)


main(sys.argv[1], sys.argv[2], sys.argv[3:])
