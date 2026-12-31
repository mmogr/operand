"""Runs bridge/tests on the interpreter it is started by, with the bridge,
SymPy and mpmath on its path. Started by scripts/test_bridge.sh with the
repository's folder, the folder python.lock's archives are installed in, and
an empty folder for what has been taken.

Several of these run at once and share the files of tests. Each takes the next
that no other has, the largest first, so none waits while another has a long
one left. For each file it has run it leaves <file>.ran in the folder, which
holds how many tests ran."""

import os
import sys
import unittest

root, engine, taken = sys.argv[1:4]
sys.path[:0] = [root, os.path.join(engine, "sympy"), os.path.join(engine, "mpmath")]
tests = os.path.join(root, "bridge", "tests")


def take(name):
    """Whether this process is the first to ask for a file of tests."""
    try:
        os.close(os.open(os.path.join(taken, name), os.O_CREAT | os.O_EXCL))
    except FileExistsError:
        return False
    return True


def size(name):
    return os.path.getsize(os.path.join(tests, name)), name


passed = True
for name in sorted((name for name in os.listdir(tests) if name.startswith("test") and name.endswith(".py")),
                   key=size, reverse=True):
    if take(name):
        suite = unittest.defaultTestLoader.discover(tests, pattern=name, top_level_dir=root)
        result = unittest.TextTestRunner(verbosity=2).run(suite)
        passed = passed and result.wasSuccessful()
        with open(os.path.join(taken, name + ".ran"), "w") as ran:
            ran.write(f"{result.testsRun}\n")
sys.exit(0 if passed else 1)
