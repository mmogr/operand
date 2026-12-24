"""Asks the bridge the requests bridge/tests/test_orders.py lists, in one
process, and prints each reply on a line of its own, in the order of that
list. Started by scripts/test_bridge.sh, several times over, with the
repository's folder, the folder python.lock's archives are installed in,
and how to ask: "forward", "reverse", for the last request first, or
"shuffled", with SymPy's own shuffle of the facts it asks put back and
seeded, which is what the replies are held against."""

import os
import sys

root, engine, how = sys.argv[1], sys.argv[2], sys.argv[3]
sys.path[:0] = [root, os.path.join(engine, "sympy"), os.path.join(engine, "mpmath")]

import sympy  # noqa: E402
import sympy.core.random  # noqa: E402

drawn = sympy.core.random._assumptions_rng.getstate()
import bridge  # noqa: E402

if sympy.core.random._assumptions_rng.getstate() != drawn:
    sys.exit("one_reply: SymPy's own shuffle of its facts was drawn from as the bridge loaded")
from bridge import orders, state  # noqa: E402
from bridge.tests import test_orders  # noqa: E402

state.record()
if how == "shuffled":
    test_orders.FACTS["shuffle"] = sympy.core.random._assumptions_shuffle
    orders.fix = lambda: sympy.core.random.seed(1)
requests = test_orders.asked()
order = list(range(len(requests)))
if how == "reverse":
    order.reverse()
replies = {place: bridge.reply(requests[place]) for place in order}
sys.stdout.write("".join(replies[place].decode("utf-8") + "\n" for place in range(len(requests))))
