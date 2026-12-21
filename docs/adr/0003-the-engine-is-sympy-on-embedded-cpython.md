# ADR 0003: The engine is SymPy, on an embedded CPython

- **Status:** Accepted, by the change that adds it.
- **Date:** 2026-12-21
- **Depends on:** [ADR 0002](0002-one-symbolic-engine-behind-one-interface.md)
- **Supersedes:** nothing
- **Superseded by:** nothing
- **Log:** [log-0003.md](log-0003.md), the arc this is written from

## Context

[ADR 0002](0002-one-symbolic-engine-behind-one-interface.md) puts every
symbolic result behind one engine. Which engine was the open arc in
[log-0003.md](log-0003.md). Its first entry asked for a licence that lets
the app be free, open source and on the App Store without asking anyone;
integration, solving, limits, series and matrices that already work; and an
engine able to run on iOS. SymPy on CPython met the first two on paper, and
nothing was known of its speed on a phone. The log's other candidates were
REDUCE, which would need its Lisp built for iOS; Giac, under the GPL; and
SymEngine, a fast core only, which ADR 0002 rules out; and Symbolica, whose
licence allows a copy to be redistributed but withholds the right to run it,
which each person must have under terms of its own.

The log confirmed four pass marks before any reading was taken, and built a
trial to read them: `make engine-trial`, which runs 27 requests in a Release
build on an iPhone Duo, cold and warm, times the launch to the engine being
ready, and cancels running calculations.

## Decision

**The engine is SymPy 1.14.0 with mpmath 1.3.0, on python.org's CPython
3.15.3, embedded.** Every mark the log confirmed is met on the phone.

What the trial's app did to meet them, carried from the log, and what the
readings below were taken with:

- the interpreter, SymPy and mpmath were the archives `python.lock` pins, by
  version and checksum, and the app carried bytecode made by the pinned
  interpreter itself;
- the interpreter ran on one thread of its own, which initialised it, and
  held no lock while idle;
- a calculation was cancelled with `PyErr_SetInterruptEx`, sent again until
  the request was over, and what the stopped request changed in SymPy and
  mpmath was undone before the next request.

## Evidence and its scope

From the log's entry of 2026-12-21 on the phone, at `ab03c45`, Release,
iPhone Duo (iPhone19,4), iOS 27.3 (24C69):

| Reading | Mark | On the phone |
| --- | --- | --- |
| Launch to engine ready, from the start of the process, the slowest of 33 launches | 3 s or less | 0.43 s |
| Warm time, median over the 27 | 100 ms or less | 1.7 ms |
| Warm time, the slowest of the 27 | 2 s or less | 18.8 ms |
| Cancel to engine free, the worst of 20 in the slowest request | 200 ms or less | 8.7 ms |

All 27 answers were right in every run, warm and cold, and again after every
cancel. On the Mac, `make engine-cancels` cancelled requests at random in
1,000 fresh processes of the pinned interpreter: of 27,000 cancels 5,423
landed, and none of the 88,000 answers asked for afterwards differed from a
clean process's. SymPy's own test suite, run on the pinned interpreter on
the Mac without its slow tests and doctests, gave 10,817 passed and 0 failed,
with 24 test files not run because they need pytest or hypothesis, and 5
tests that raised: three for what this interpreter lacks, and two in
SymPy's own runner, as they do under Python 3.14. The log names each.

The scope:

- Every reading on a phone is from one iPhone Duo on iOS 27.3, in one run.
  Nothing is known of the spread between runs.
- None is from an older iPhone. The oldest the app supports is the iPhone
  11, and how the engine performs there is not known.
- The 27 requests, and the 88 of `make engine-cancels`, are what was timed
  and tested. SymPy's own suite was run on the Mac, not on the phone.
- The `Engine ready` interval on the phone is the app's own printed figure;
  it was compared with Instruments on the simulator only.

## What it costs

- **Size.** The engine is about 137 MB of the app as built: 136.6 MB of the
  138.9 MB, as 24.2 MB of frameworks and 112.4 MB of Python. No mark is set,
  and trimming the standard library is later work.
- **Memory.** 64.4 MB with the engine loaded and idle, as the process's
  footprint. No mark is set.
- **Versions.** SymPy 1.14.0's classifiers name Python up to 3.13, and the
  interpreter is 3.15. That it works is the readings and the test suite
  above, not a promise of either project.
- **What cannot be cancelled.** A single call of C that never looks for a
  signal runs to its end before the engine is free. Two were found: sorting
  millions of numbers, and a sum over an iterator written in C.
- **What is undone after a cancel.** The state that can be reached from
  SymPy's and mpmath's modules, recorded as the engine becomes ready. State
  kept by C code or by Python's own library is not recorded. What is
  recorded was tested through 88 requests.

## Kill criterion

Two readings:

1. `make engine-trial DEVICE=<identifier> TEAM=<identifier>` on an iPhone
   Duo prints each of the four marks above with "meets it" or "MISSES IT".
   Today each meets it.
2. `make engine-cancels` on the Mac prints how many of the later answers
   differ from a clean process's. Today it is 0 of 88,000.

The decision is revisited when `make engine-trial` prints "MISSES IT" for a
mark on an iPhone Duo, or when `make engine-cancels` finds a later answer
that differs and putting back the state cannot be made to hold it. The first
answer, as the log's first entry says, is to try REDUCE behind the same
`EngineInterface`, in the same trial.

## Amendment, 2026-12-22: SymPy's tests that need pytest

The evidence above names 24 of SymPy's test files that did not run, because
they import pytest or hypothesis. `make engine-sympy-tests` runs SymPy's
suite with pytest and hypothesis, pinned in `python.lock` as development
tools, on the pinned interpreter on the Mac, one subpackage to a process.
Across SymPy's 39 subpackages with tests, as
[log-0003.md](log-0003.md)'s entry of 2026-12-22 records each:

| Passed | Failed | Skipped | Expected to fail | Expected to fail, passed | Errors |
| --- | --- | --- | --- | --- | --- |
| 12,649 | 182 | 493 | 330 | 4 | 1 |

The 24 files ran; 23 have no test that failed, and the other,
`sympy/testing/tests/test_runtests_pytest.py`, has six, each on the paths
of SymPy's source tree. No test of matrices, polys, solvers, integrals,
series, simplify or functions failed. Of the 182 failures and the error, 174
are an optional package this interpreter does not have, two are processes,
which iOS does not have, six compare paths of SymPy's source tree, and one
asks for a symbol's identity and fails only after other tests; the log names
each. None is a wrong answer, and the decision stands. The scope is
the Mac's simulator, not the phone, as for SymPy's suite above.
