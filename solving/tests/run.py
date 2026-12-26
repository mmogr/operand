"""Runs solving/tests on the interpreter it is started by, with mpmath on its
path and no SymPy, which none of it may need. Started by
scripts/measure_solve.sh with the repository's folder and the folder
python.lock's archives are installed in."""

import os
import sys
import unittest

root, engine = sys.argv[1], sys.argv[2]
sys.path[:0] = [root, os.path.join(engine, "mpmath")]
suite = unittest.defaultTestLoader.discover(os.path.join(root, "solving", "tests"), top_level_dir=root)
result = unittest.TextTestRunner(verbosity=1).run(suite)
sys.exit(0 if result.wasSuccessful() and result.testsRun > 0 else 1)
