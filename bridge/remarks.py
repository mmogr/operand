"""What a result says beside itself: a set of the kinds below, and none for a
result that needs no word. The app holds the same kinds in the same order,
says what each of them means, and makes the sentences from the set
(EngineResult.Remark, in Sources/EngineInterface/Remark.swift).

A kind is added in this file alone: a name for it, and its place in KINDS.
bridge/tests/test_fixture.py holds them to the app's, through the remarks of
fixtures/expressions.json.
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

# Each kind, in the order they are written in.
KINDS = (EVERY_EXCEPT, WHOLE, WHOLE_BUT_ZERO, REAL_ONLY, OTHERS_ARE_NOT_LISTED,
         NOT_WHERE_IT_DIVIDES_BY_ZERO, NOT_WHERE_A_ROOT_IS_NEGATIVE)


def in_order(said):
    """The kinds of the set `said`, in their order. One that is not a kind, or
    kinds that contradict one another, are a mistake of the bridge's: what is
    left out of every number goes with no other, and a family's k is any whole
    number or any but 0."""
    said = set(said)
    if not said <= set(KINDS) or EVERY_EXCEPT in said and len(said) > 1 or {WHOLE, WHOLE_BUT_ZERO} <= said:
        raise ValueError("not a remark: %s" % sorted(said))
    return [kind for kind in KINDS if kind in said]
