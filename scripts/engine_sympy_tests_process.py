"""Runs one subpackage of SymPy's tests with pytest, in the interpreter it is
started by, and prints, as its last line, a JSON object of the counts and of
each failure or error with the first line of its message. Started by
scripts/engine_sympy_tests.py with the subpackage's folder, a scratch folder
to run in, and the folders of the archives to import.

Run on the Mac by `simctl spawn`, the interpreter has no booted device to ask
the system's name and version of, so platform.ios_ver answers with fixed
values. The tests SymPy marks slow or too slow are left out, and so are the
doctests, which pytest does not collect unless asked. A test file that cannot
be collected is an error of its own, and the rest of the subpackage runs.
"""

import json
import os
import platform
import sys

# SymPy's tests raise pytest's own skips and expected failures only when this
# is set before SymPy is first imported, as SymPy's conftest.py sets it; set
# later, they raise SymPy's own, which pytest counts as failures.
sys._running_pytest = True

target, scratch = sys.argv[1], sys.argv[2]
sys.path[:0] = sys.argv[3:]
# The interpreter's own folder beside lib-dynload holds its sysconfig data.
sys.path.append(os.path.dirname(next(path for path in sys.path if path.endswith("lib-dynload"))))
platform.ios_ver = lambda *_, **__: platform.IOSVersionInfo("iOS", "27.1", "iPhone", True)
os.chdir(scratch)

import pytest  # noqa: E402

KINDS = ("passed", "failed", "skipped", "xfailed", "xpassed", "error")


class Counts:
    def __init__(self):
        self.found = {}

    def pytest_terminal_summary(self, terminalreporter):
        stats = terminalreporter.stats
        self.found = {kind: len(stats.get(kind, [])) for kind in KINDS}
        self.found["problems"] = [
            [kind, report.nodeid, first_line(report)] for kind in ("failed", "error") for report in stats.get(kind, [])]


def first_line(report):
    crash = getattr(report.longrepr, "reprcrash", None)
    text = crash.message if crash is not None else str(report.longrepr)
    return (text.strip().splitlines() or [""])[0][:300]


counts = Counts()
status = pytest.main([target, "-q", "-p", "no:cacheprovider", "-m", "not slow and not tooslow", "--tb=short",
                      "--continue-on-collection-errors", "-W", "ignore::pytest.PytestUnknownMarkWarning"], plugins=[counts])
counts.found["status"] = int(status)
print(json.dumps(counts.found))
