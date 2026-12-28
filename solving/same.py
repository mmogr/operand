"""Whether two replies to one equation are the same answer, written another way.

They are where the failure or what is said beside the solutions is the same;
the solutions are as many and in the same order, and equal as numbers to 40
digits, with other names at three sets of real numbers; the check is no
weaker; and no solution is written with more nodes. Any other difference is a
change that is read.
"""

import random

import mpmath as mp

from .text import listed
from .values import WHOLE, NoValue, Unread, names, nodes, value

CHECKS = ("no", "numerically", "symbolically")
SETS, TRIES = 3, 40
EQUAL = mp.mpf(10) ** -40


def difference(before, after):
    """What makes `after` another answer than `before`, both decoded; or ""."""
    if before.get("failed") != after.get("failed"):
        if "failed" in before and "failed" in after:
            return "another sentence"
        return "an answer in the place of a sentence" if "failed" in before else "a sentence in the place of an answer"
    if "failed" in before:
        return ""
    if any(before.get(said) != after.get(said) for said in ("remarks", "only-where")):
        return "something else is said beside it"
    ones, others = (listed(reply["forms"][0]["expression"]) for reply in (before, after))
    if len(ones) != len(others):
        return "%d solutions and not %d" % (len(others), len(ones))
    if before["forms"][0]["approximate"] != after["forms"][0]["approximate"]:
        return "exact in one and rounded in the other"
    if CHECKS.index(after["checked"]) < CHECKS.index(before["checked"]):
        return "a weaker check"
    for (_, _, one), (_, _, other) in zip(ones, others):
        if one != other and nodes(other) > nodes(one):
            return "a solution written longer"
        if one != other and not _equal(one, other):
            return "a solution that is another number"
    return ""


def _equal(one, other):
    """Whether two structures are equal at SETS sets of numbers for the names."""
    draws, held = random.Random(0), 0
    unknown = sorted(names(one) | names(other))
    for index in range(TRIES):
        at = {name: mp.mpf(draws.choice((1, -1, 1)) * draws.uniform(.1, 9)) for name in unknown}
        at[WHOLE] = (-2, 1, 5, 0)[index % 4]
        try:
            with mp.workdps(60):
                left = value(one, at)
        except (NoValue, Unread):
            left = None
        try:
            with mp.workdps(60):
                right = value(other, at)
        except (NoValue, Unread):
            right = None
        if (left is None) != (right is None):
            return False
        if left is None:
            continue
        if abs(left - right) > EQUAL * max(1, abs(left)):
            return False
        held += 1
        if held == SETS:
            return True
    return False
