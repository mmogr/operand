"""An answer to an equation with letters in it, in every case: each with what it asks of the letters, and whether they
are all there are.

What solve finds is under statements of the letters, such as a ≠ 0 of b/a for a·x = b (stands.Needs). It is the first case,
with every one of them said. Where one of them fails is a case too, and is found by the same solver and no other rule:

- where a part is to be other than 0, the letter that makes it 0 is put into the equation as it was typed, 0 for a in
  0·x = b, and solve is asked of that, whose answer may be in cases itself;
- where a bound fails that every solution is under, there is no solution, as of eˣ = a where a ≤ 0. That is said where the
  value of the bound always has one, so that what is not above it is at or below it.

No two cases hold together: one of a part that is 0 is under what the parts before it are not. Those with one answer are
one case, a case shown to be met by no numbers is none, and what always holds is not said, nor what the parts that are 0
in the same case decide, as that k ≠ 0 where k = 1. What is not worked out is
said not to be: a part no one letter makes 0, a bound with another side that is not told, a statement too long to write, a
case past MOST_CASES or MOST_DEEP, one with 0 to a power with a letter in it, and one that fails or is stopped in the
middle. Nothing that goes wrong in the others is a fault of the first case, which is given then as it is.

Asking again is bounded by how often, MOST_ASKED, and not by a clock: each asking is of an equation with a letter fewer, and
is under the limits that the first is. a/(x − b) + c/(x − d) + g/(x − h) = 0 is asked 13 times more, and takes 8 times as long.
"""

import sympy

from . import build, coding, decide, inner, limits, rows, stands, state, write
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


class Case:
    """A case: what each letter that is put in is, what else is to be 0, the other statements, and the case."""

    def __init__(self, at, zeros, asked, content):
        self.at, self.zeros, self.asked, self.content = at, zeros, asked, content

    def is_as(self, other):
        return (self.at, self.zeros, self.asked, self.content) == (other.at, other.zeros, other.asked, other.content)


class There:
    """What solve says where a part is 0: the part, what makes it so, the cases, and whether they are all."""

    def __init__(self, part, at, those, is_whole):
        self.part, self.at, self.cases, self.is_whole = part, at, those, is_whole

    def is_as(self, other):
        """Whether the two are one, where the product of their parts is 0: x·ln x is not where x is 0, as it has no value."""
        return len(self.cases) == len(other.cases) and all(map(Case.is_as, self.cases, other.cases)) and not any(
            need.free_symbols for there in (self, other) for need in stands.needs_of(there.part.value - there.part.bound))


def cases(structure, said, letters, ask):
    """The cases of an answer, as cases.py takes them, and whether they are all: `said` is what solve says of the equation,
    a structure, and `ask` gives what it says of another, and raises where it says nothing."""
    if said.needs is None and _is_none_at_some(said):
        return [dict(said.content)], False
    first = _written(Case({}, (), _all(said.needs) if said.needs else None, said.content), letters)
    work = _Work(ask)
    try:
        found, is_whole = work.split(structure, said, 0) if said.needs else ([], False)
        given = [_written(case, ()) for case in found]
    except (Exception, KeyboardInterrupt):  # noqa: BLE001 - the case that was asked for is given all the same
        state.restore()
        return [first], False
    is_whole = is_whole and None not in given
    given = [given[0] or first, *filter(None, given[1:])] if given else [first]
    if len(given) == 1 and "where" in given[0]:
        is_whole = False
        if _is_none_at_some(said) and given[0]["where"][0][0] == "some":
            # The remark says it, and says why.
            given = [dict(said.content)]
    return given, is_whole


def _is_none_at_some(said):
    """Whether a remark says that a solution is none at some values of the letters."""
    return bool(OF_SOME_VALUES & {*said.content.get("remarks", ())})


def _all(needs):
    return [*needs.bounds, *needs.apart]


def _written(case, letters):
    """A case as cases.py takes it, or None where what it is under is not written. For the first, whose equation has
    `letters`, the names are said in the place of what is not written."""
    equal = list(case.at.items())
    for value in case.zeros:
        equal += (decide.where_0(value) or {min(sympy.expand(value), value, key=sympy.count_ops): sympy.S.Zero}).items()
    where = [["eq", _side(thing), _side(value)] for thing, value in equal]
    asked = [*map(coding.Name, letters)] if case.asked is None else \
        stands.sentence(list(map(stands.as_a_letter, case.asked)), limits.MOST_JOINED)
    if any(isinstance(one, str) for one in asked):
        if not letters:
            return None
        asked = [["some", *sorted(asked)]]
    where += asked
    return {"where": where, **case.content} if where else dict(case.content)


def _side(value):
    return write.write(inner.as_given(value))


class _Work:
    """The cases of one equation, as they are found."""

    def __init__(self, ask):
        # What solve said of each equation, as one letter after another is put in either way round.
        self.ask, self.left, self.said = ask, MOST_ASKED, {}

    def split(self, structure, said, deep):
        """Each case of what solve says of an equation, that which it says first, and whether they are all."""
        needs, first = said.needs, _all(said.needs)
        found, is_whole = [], not _is_none_at_some(said) and all(_is_told_past(one, needs) for one in needs.bounds)
        for part in _not_passed(needs):
            there = self._where_0(structure, part, deep)
            if there is None:
                is_whole = False
            elif _is_the_same(said.content, there):
                first.remove(part)
            else:
                found.append(there)
                is_whole = is_whole and there.is_whole
        cases = [Case({}, (), first, said.content), *_past_the_bounds(said), *_apart(found)]
        return cases[:MOST_CASES], is_whole and len(cases) <= MOST_CASES

    def _where_0(self, structure, part, deep):
        """What solve says where a part is 0 (`There`), or None where that is not told."""
        at = _where_0(part.value - part.bound)
        if at is None or deep == MOST_DEEP:
            return None
        ((letter, value),) = at.items()
        try:
            there = build.put(structure, coding.Name(letter.name), _side(value))
            said = self._says(there)
            if said is None or said.needs is None:
                return None
            return There(part, at, *self.split(there, said, deep + 1))
        except KeyboardInterrupt:
            # The time there is has run out: nothing more is asked.
            state.restore()
            self.left = 0
        except (Failed, coding.Refused, rows.Declined):
            pass
        except Exception:  # noqa: BLE001 - a case that fails is not given
            state.restore()
        return None

    def _says(self, structure):
        """What solve says of an equation, or None where it has been asked as often as it may be, or fails."""
        key = coding.encoded_structure(structure)
        if key not in self.said:
            if not self.left:
                return None
            self.left, self.said[key] = self.left - 1, None
            self.said[key] = self.ask(structure)
        return self.said[key]


def _where_0(part):
    """Where a part is 0, as what one letter in it is, or None. Where that letter is times what has others in it, as x is in
    d·x + 1, the part is so only where what is beside it is a number, as then it is not 0 where the other letters make it
    that number alone: −1/d has no value where d is 0, and nor is the part 0 there."""
    at = decide.where_0(part)
    for name in sorted(part.free_symbols, key=str) if at is None and part.is_polynomial(*part.free_symbols) else ():
        beside = part.subs(name, 0)
        if sympy.degree(part, name) == 1 and not beside.free_symbols:
            return {name: -beside / part.diff(name)}
    return at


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
    """The cases past each bound of the solutions that has another side to tell of, one after another."""
    needs = said.needs
    told = [one for one in needs.bounds if _is_told_past(one, needs)]
    for one in [*told]:
        # p < 3 follows from p ≤ 3/2, and what is past it is past that.
        beside = [other for other in told if other is not one]
        told = beside if beside and decide.is_shown([one], beside) else told
    held, found = [*_not_passed(needs), *needs.read], []
    none = {"failed": "no-real-solution" if REAL_ONLY in said.content.get("remarks", ()) else "no-solution"}
    for one in told:
        asked = decide.both(held, decide.asks(one.value, _NOT[one.relation], one.bound))
        found += [Case({}, (), asked, none)] if asked is not None and not decide.is_never(asked) else []
        held.append(one)
    return found


def _is_the_same(content, there):
    """Whether what is said where a part is 0 is what is said where it is not."""
    if not _is_one(there):
        return False
    other = there.cases[0].content
    if "failed" in content or "failed" in other:
        return content == other
    if content.get("remarks") != other.get("remarks"):
        return False
    ours, theirs = ([_root(root) for root in _solutions(one)] for one in (content, other))
    ours = [inner.constant(root.subs(there.at)) for root in ours]
    return len(set(ours)) == len(theirs) and not any(root.has(*decide.NO_VALUE) for root in ours) and all(
        any(decide.is_zero(root - one) for one in theirs) for root in ours)


def _solutions(content):
    form = content["forms"][0]["expression"]
    return form[1:] if form[0] == "list" else [form]


def _root(solution):
    return build.build(solution[2], root=rows.odd_root)


def _apart(found):
    """The cases where a part is 0, each under what those before it are not. Of the parts with the same cases where they
    are 0 it is the product that is, and those with one answer all the way come first."""
    groups = []
    for there in found:
        same = next((group for group in groups if group[0].is_as(there)), None)
        if same is None:
            groups.append([there])
        else:
            same.append(there)
    given, before = [], []
    for group in sorted(groups, key=lambda group: not _is_one(group[0])):
        parts = [there.part for there in group]
        product = (sympy.Mul(*(part.value - part.bound for part in parts)),) if len(group) > 1 else ()
        for case in group[0].cases:
            given += _within(Case(case.at, product + case.zeros, case.asked, case.content), {} if product else group[0].at, before)
        before += parts
    return given


def _is_one(there):
    """Whether what solve says where a part is 0 is one answer, whatever the other letters are."""
    return there.is_whole and len(there.cases) == 1 and not (there.cases[0].asked or there.cases[0].at or there.cases[0].zeros)


def _within(case, at, before):
    """A case where the letters `at` some values have been put in, and none of the parts `before` is 0; or none where
    that is so at no real numbers."""
    at = {**{name: value.subs(case.at) for name, value in at.items()}, **case.at}
    if any(value.has(*decide.NO_VALUE) for value in at.values()):
        return []
    # What is not 0 for a value put in to be one: that d is not 0 is said by x = −1/d.
    said = [need for value in at.values() for need in stands.needs_of(value)]
    apart = [(part.value - part.bound).subs(at) for part in before]
    asked = decide.both(
        [one for one in case.asked if one.relation != decide.NE or not stands.is_none_at(said, one.value - one.bound)],
        *(decide.asks(value, decide.NE) for value in apart if not value.has(*decide.NO_VALUE)))
    if asked is None or decide.is_never(asked) or any(_is_never_real(value, asked) for value in at.values()):
        return []
    zeros = [_left_to_be_0(value.subs(at), [*said, *(one.value - one.bound for one in asked if one.relation == decide.NE)])
             for value in case.zeros]
    if not all(value.free_symbols for value in zeros):
        return []
    return [Case(at, tuple(zeros), [one for one in asked if not _is_decided(one, zeros)], case.content)]


def _is_decided(one, zeros):
    """Whether what is to be other than a number is, as some parts are 0: none of them can be where it is that number, as
    k − 1 is not 0 where k is."""
    at = _where_0(one.value - one.bound) if one.relation == decide.NE else None
    left = [value.subs(at) for value in zeros] if at else []
    return any(value.is_number and not value.has(*decide.NO_VALUE) and decide.is_zero(value) is False for value in left)


def _left_to_be_0(product, others):
    """What is 0 of a product that is, beside `others` that are not: 1 where that is none of it. A power is 0 where what is
    raised is."""
    return sympy.Mul(*(factor.base if factor.is_Pow and factor.exp.is_positive else factor
                       for factor in sympy.Mul.make_args(product) if not stands.is_none_at(others, factor)))


def _is_never_real(value, asked):
    """Whether what a letter is to be is no real number at any real numbers of the others at which what is `asked` holds,
    as 1/(2b + i) is none, nor ∛a·e^(2iπ/3) where a is not 0."""
    if not value.has(sympy.I) or not decide.is_short(value):
        return False
    real = {name: sympy.Dummy(real=True) for name in value.free_symbols}
    past = sympy.factor(sympy.im(sympy.expand_complex(value.xreplace(real)))).xreplace({one: name for name, one in real.items()})
    found = decide.asks(past, decide.NE)
    return found is not None and {*found} <= {*asked}
