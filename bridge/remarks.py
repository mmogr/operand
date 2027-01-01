"""What a result says beside itself: a set of the kinds below, and none for a
result that needs no word. The app holds the same kinds in the same order,
says what each of them means, and makes the sentences from the set
(EngineResult.Remark, in Sources/EngineInterface/Remark.swift).

A kind is added in this file alone: a name for it, and its place in KINDS.
bridge/tests/test_fixture.py holds them to the app's, through the remarks of
fixtures/expressions.json.

What is said of a family's whole number is in an answer's form as it crosses to the app
(cases.py), and is a kind here for the operations alone.
"""

# Of the numbers an equation true at every other one leaves out.
EVERY_EXCEPT = "every-number-except"
# Of families of solutions: that k is any whole number, or any but 0.
WHOLE = "any-whole-number"
WHOLE_BUT_ZERO = "any-whole-number-except-zero"
# Of a list of roots that holds the real ones alone.
REAL_ONLY = "real-solutions-only"
# Of the first of the n roots of an nth power, where the others are too long to give.
OTHERS_ARE_NOT_LISTED = "others-are-not-listed"
# Where a root is none at some values of the other names: as the equation divides by
# 0 there, and as a square root is to be what no square root is.
NOT_WHERE_IT_DIVIDES_BY_ZERO = "not-where-it-divides-by-zero"
NOT_WHERE_A_ROOT_IS_NEGATIVE = "not-where-a-root-is-negative"

# Each kind an answer is written with, in the order they are written in.
KINDS = (EVERY_EXCEPT, REAL_ONLY, OTHERS_ARE_NOT_LISTED, NOT_WHERE_IT_DIVIDES_BY_ZERO, NOT_WHERE_A_ROOT_IS_NEGATIVE)
# Those that say of a solution that it is none at some values of the other names.
OF_SOME_VALUES = {NOT_WHERE_IT_DIVIDES_BY_ZERO, NOT_WHERE_A_ROOT_IS_NEGATIVE}


def in_order(said):
    """The kinds of `said`, in their order. One that is not a kind of KINDS, or
    kinds that contradict one another, are a mistake of the bridge's: what is
    left out of every number goes with no other."""
    if any(kind not in KINDS for kind in said) or EVERY_EXCEPT in said and len(set(said)) > 1:
        raise ValueError("not a remark: %s" % (said,))
    return [kind for kind in KINDS if kind in said]
