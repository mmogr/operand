"""Runs SymPy's own tests with pytest, one subpackage to a process, and
prints the counts for each subpackage and in all, then each failure and
error with the first line of its message. Started by
scripts/engine_sympy_tests.sh with a scratch folder, the folder SymPy and the
tools are installed in, and the command that runs the interpreter.

Each of SymPy's subpackages that holds a `tests` folder anywhere in it is
one process, and its counts cover every test under it.
"""

import concurrent.futures
import json
import os
import subprocess
import sys

TOOLS = ["sympy", "mpmath", "pytest", "pluggy", "iniconfig", "packaging", "pygments", "hypothesis",
         "sortedcontainers"]
KINDS = ("passed", "failed", "skipped", "xfailed", "xpassed", "error")
AT_ONCE = max(1, (os.cpu_count() or 2) - 2)
LIMIT = 3600


def subpackages(sympy):
    found = []
    for name in sorted(os.listdir(sympy)):
        folder = os.path.join(sympy, name)
        if os.path.isdir(folder) and any("tests" in dirs for _, dirs, _ in os.walk(folder)):
            found.append(name)
    return found


def main(scratch, engine, command):
    sympy = os.path.join(engine, "sympy", "sympy")
    paths = [os.path.join(engine, tool) for tool in TOOLS]
    process = os.path.join(scratch, "engine_sympy_tests_process.py")

    def run(name):
        folder = os.path.join(scratch, "run-" + name)
        os.makedirs(folder)
        try:
            done = subprocess.run([*command, process, os.path.join(sympy, name), folder, *paths],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=LIMIT)
        except subprocess.TimeoutExpired:
            return name, {"status": -1, "problems": [["error", name, "did not end within %d s" % LIMIT]]}
        lines = done.stdout.decode("utf-8", "replace").splitlines()
        try:
            return name, json.loads(lines[-1])
        except (IndexError, ValueError):
            return name, {"status": done.returncode, "problems": [["error", name, "ended with no counts: %s"
                                                                   % " | ".join(lines[-3:])]]}

    names = subpackages(sympy)
    with concurrent.futures.ThreadPoolExecutor(AT_ONCE) as pool:
        results = dict(pool.map(run, names))
    total = {kind: 0 for kind in KINDS}
    print("%-18s %s" % ("subpackage", " ".join("%8s" % kind for kind in KINDS)))
    for name in names:
        counts = results[name]
        for kind in KINDS:
            total[kind] += counts.get(kind, 0)
        print("%-18s %s" % (name, " ".join("%8d" % counts.get(kind, 0) for kind in KINDS)))
    print("%-18s %s" % ("all %d" % len(names), " ".join("%8d" % total[kind] for kind in KINDS)))
    for name in names:
        for kind, test, line in results[name].get("problems", []):
            # pytest names a test from the subpackage's folder.
            print("%s: sympy/%s/%s: %s" % (kind, name, test, line))
    if any(results[name].get("status", 0) not in (0, 1) and not results[name].get("problems") for name in names):
        sys.exit("engine_sympy_tests: a process ended without running its tests")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
