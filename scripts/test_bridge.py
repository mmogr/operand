"""Runs bridge/tests on the interpreter it is started by, with the bridge,
SymPy and mpmath on its path. Started by scripts/test_bridge.sh with the
repository's folder and the folder python.lock's archives are installed in."""

import os
import sys
import unittest

root, engine = sys.argv[1], sys.argv[2]
sys.path[:0] = [root, os.path.join(engine, "sympy"), os.path.join(engine, "mpmath")]
suite = unittest.defaultTestLoader.discover(os.path.join(root, "bridge", "tests"), top_level_dir=root)
result = unittest.TextTestRunner(verbosity=2).run(suite)
sys.exit(0 if result.wasSuccessful() and result.testsRun > 0 else 1)
