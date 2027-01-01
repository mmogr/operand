"""An answer to an equation with letters in it, in every case: each with what it asks of the letters, and whether they
are all there are.

What solve finds is under statements of the letters, such as a ≠ 0 of b/a for a·x = b (stands.Needs). It is the first case,
with every one of them said. Where one of them fails is a case too, and is found by the same solver and no other rule:

- where a part is to be other than 0, the letter that makes it 0 is put into the equation as it was typed, 0 for a in
  0·x = b, and solve is asked of that, whose answer may be in cases itself;
- where a bound fails that every solution is under, there is no solution, as of eˣ = a where a ≤ 0. That is said where the
  value of the bound always has one, so that what is not above it is at or below it.

Which letter makes a part 0, which cases are one and what of them is said is what places.py says. What is not worked out
is said not to be: a part that no letter is found to make 0, a bound with another side that is not told, a statement too
long to write, a case past MOST_CASES or MOST_DEEP, one with 0 to a power with a letter in it, and one that fails or is
stopped in the middle. Nothing that goes wrong in the others is a fault of the first case, which is given then as it is.

Asking again is bounded by how often, MOST_ASKED, and not by a clock, and each asking is under the limits that the first is.
a/(x − b) + c/(x − d) + g/(x − h) = 0 is asked 13 times more, and takes 8 times as long.
"""

import sympy

from . import build, coding, decide, inner, places, rows, stands, state, write
from .places import Place
from .remarks import OF_SOME_VALUES, REAL_ONLY
from .sentences import Failed

# How many cases an answer is given in, how many letters are put in one after another on the way to one, and
# how many times solve is asked in all.
MOST_CASES, MOST_DEEP, MOST_ASKED = 8, 3, 16
_NOT = {decide.GE: decide.LT, decide.GT: decide.LE, decide.LE: decide.GT, decide.LT: decide.GE}


class Said:
    """What solve says of an equation: a case as cases.py has it, without where it holds, and what it is under, or None
    where that is not told."""

    def __init__(self, content, needs):
        self.content, self.needs = content, needs


def cases(structure, said, letters, ask):
    """The cases of an answer, as cases.py takes them, and whether they are all: `said` is what solve says of the equation,
    a structure, and `ask` gives what it says of another, and raises where it says nothing."""
    if said.needs is None:
        return [dict(said.content) if _is_none_at_some(said) else _written([["some", *sorted(letters)]], said.content)], False
    first = _written(Place().under(_all(said.needs)).where(), said.content)
    work = _Work(structure, said, ask)
    try:
        work.work(Place())
        found = [(place.where(), content) for place, content in work.joined()]
    except (Exception, KeyboardInterrupt):  # noqa: BLE001 - the case that was asked for is given all the same
        state.restore()
        return [first], False
    given = [_written(where, content) for place, (where, content) in enumerate(found)
             if where is not None and (not place or where[0][0] != "some")]
    is_of_some = "where" in given[0] and given[0]["where"][0][0] == "some"
    # A remark that says it says why.
    given = [dict(said.content)] if len(given) == 1 and is_of_some and _is_none_at_some(said) else given
    is_all = len(given) == len(found) <= MOST_CASES and not is_of_some and ("where" not in given[0] or len(given) > 1)
    return given[:MOST_CASES], work.is_whole and is_all


def _written(where, content):
    return {"where": where, **content} if where else dict(content)


def _is_none_at_some(said):
    """Whether a remark says that a solution is none at some values of the letters."""
    return bool(OF_SOME_VALUES & {*said.content.get("remarks", ())})


class _Work(places.Cases):
    """The cases of one equation, as they are found."""

    def __init__(self, structure, first, ask):
        super().__init__()
        # What solve said of each equation, as one letter after another is put in either way round.
        self.structure, self.ask, self.left = structure, ask, MOST_ASKED
        self.answers = {coding.encoded_structure(structure): first}

    def at(self, place):
        said = self._says(place)
        if said is None or said.needs is None:
            raise Failed("could-not-do-this")
        needs = said.needs
        try:
            parts, passed = ([one for part in those for one in place.factors(part.value - part.bound)]
                             for those in (_not_passed(needs), needs.apart))
        except places.Never:
            raise Failed("could-not-do-this") from None
        self.is_whole = self.is_whole and not _is_none_at_some(said) and all(_is_told_past(one, needs) for one in needs.bounds)
        parts = [*dict.fromkeys(parts)]
        self.said.append((place.but(*parts, *passed).under(needs.bounds), said.content))
        self.said += [(place.but(*parts).under(asked), none) for asked, none in _past_the_bounds(said)]
        return place, self._in_order(parts, place)

    def _in_order(self, parts, place):
        """The parts with those first whose being 0 leaves one answer, whatever the other letters are, and those with one
        answer beside one another."""
        alone = []
        for part in parts:
            there, is_all = self.where_0(part, place)
            said = [self._says(one) for one in there]
            is_one = is_all and all(one and one.needs and not _all(one.needs) for one in said)
            alone.append(said[0].content if is_one and said else None)
        return sorted(parts, key=lambda part: alone.index(alone[parts.index(part)]) if alone[parts.index(part)] else len(parts))

    def _says(self, place):
        """What solve says of the equation at a place, or None where that is too far on, or it has been asked as often as it
        may be, or fails."""
        structure = self.structure
        if len(place.fixed) > MOST_DEEP:
            return None
        try:
            for letter, value in place.fixed.items():
                structure = build.put(structure, coding.Name(letter.name), write.write(value, True))
        except (Failed, rows.Declined):
            return None
        key = coding.encoded_structure(structure)
        if key not in self.answers:
            if not self.left:
                return None
            self.left, self.answers[key] = self.left - 1, None
            self.answers[key] = self._asked(structure)
        return self.answers[key]

    def _asked(self, structure):
        try:
            return self.ask(structure)
        except KeyboardInterrupt:
            # The time there is has run out: nothing more is asked.
            state.restore()
            self.left = 0
        except (Failed, coding.Refused, rows.Declined):
            pass
        except Exception:  # noqa: BLE001 - a case that fails is not given
            state.restore()
        return None

    @staticmethod
    def is_the_same(answer, place, its):
        """Whether what is said of an equation is what is said of it at a place."""
        if "failed" in answer or "failed" in its:
            return answer == its
        if answer.get("remarks") != its.get("remarks"):
            return False
        ours, theirs = ([_root(root) for root in _solutions(one)] for one in (answer, its))
        ours = [root.subs(place.fixed) for root in ours]
        if any(root.has(*decide.NO_VALUE) for root in ours):
            return False
        ours = {inner.constant(root) for root in ours}
        return len(ours) == len(theirs) and all(any(decide.is_zero(root - one) for one in theirs) for root in ours)


def _all(needs):
    return [*needs.bounds, *needs.apart]


def _is_told_past(one, needs):
    """Whether there is no solution where a bound fails, and the value of it is then past the bound."""
    return needs.is_alike and one.relation in _NOT and one not in needs.read \
        and decide.real_where(one.value) == [] and not stands.needs_of(one.value)


def _not_passed(needs):
    """The parts whose being 0 is a case of its own: not one that is 0 only where a bound fails, as a is in a > 0, unless
    the method divided by it, and so does not tell that there is no solution past the bound where it is 0."""
    def is_passed(part, one):
        upper, under = sympy.fraction(sympy.together(one.value - one.bound))
        return stands.is_none_at((upper, under) if one.relation in decide.LOOSE else (under,), part.value - part.bound)
    return [part for part in needs.apart if not any(
        is_passed(part, one) and (part not in needs.taken or not _is_told_past(one, needs))
        for one in needs.bounds if one.relation in _NOT)]


def _past_the_bounds(said):
    """What holds past each bound of the solutions that has another side to tell of, one after another, and that there is
    no solution there."""
    needs = said.needs
    told = [one for one in needs.bounds if _is_told_past(one, needs)]
    for one in [*told]:
        # p < 3 follows from p ≤ 3/2, and what is past it is past that.
        beside = [other for other in told if other is not one]
        told = beside if beside and decide.is_shown([one], beside) else told
    held, found = [*needs.read], []
    none = {"failed": "no-real-solution" if REAL_ONLY in said.content.get("remarks", ()) else "no-solution"}
    for one in told:
        asked = decide.both(held, decide.asks(one.value, _NOT[one.relation], one.bound))
        found += [(asked, none)] if asked is not None and not decide.is_never([*_not_passed(needs), *asked]) else []
        held.append(one)
    return found


def _solutions(content):
    form = content["forms"][0]["expression"]
    return form[1:] if form[0] == "list" else [form]


def _root(solution):
    return build.build(solution[2], root=rows.odd_root)
