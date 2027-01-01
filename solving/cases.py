"""An answer in cases, each with where it holds: its text, and whether it is right.

    x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where a = 0 and b ≠ 0 || ! every-number ; only where a = 0 and b = 0

Each case is as `text.py` has an answer of one, and an answer that says some cases are not given ends in OTHERS.

A case is judged at real numbers put in for the letters at which what it says of them holds: there its solutions are to
be all there are, each with a value and each one, or there is to be none, or every number is to be one, or the equation
is to have no value at any. At numbers at which two cases hold, the answer is false, as they are never to hold together;
and at numbers at which none does it is false too, unless it says that some are not given. The numbers are those that
`judge.py` draws; those at which each letter, each two and all are 0, or are equal or opposite; and of each case numbers
that meet it, and those on the edge of each statement of it and a little to each side. A letter on an edge that no decimal
is, as ∛2 + e, is taken for the edge itself, to the digits there are; any other number is what it is.

It has no code of the engine's, and what a case says is not worked out again from the equation: it is held to it.
"""

import random

import mpmath as mp

from . import judge, text, truth
from .judge import Verdict
from .values import ON_AN_EDGE, NoValue, TooLong, Unread, names, value

APART, OTHERS = " || ", "others not given"
EVERY, NOT_DEFINED = "every-number", "not-defined"
SENTENCES = judge.NONE + (EVERY, NOT_DEFINED)
# How many sets of numbers that meet a case are looked for, and how many are drawn for each.
MEETING, TRIES = 4, 12
# How many of them a case is held at to all the solutions there are, which takes the most time by far. At the others each
# solution listed is to be one.
SEARCHED = 12
# The size of the numbers at which no more than that is asked: past it a hyperbolic function has no digits left to undo.
MODERATE = 10
# The numbers a letter is given with: few binary digits, so that what is worked out of them is as exact as it is typed.
PLAIN = [mp.mpf(number) for number in ("0.5", "1", "1.5", "2", "2.5", "3", "0.75", "5", "0.25", "4")]
SEED = 20261231


def written(cases, is_whole):
    """The text of an answer in cases, each decoded as `text.reply` takes it."""
    return APART.join([_written(case) for case in cases] + ([] if is_whole else [OTHERS]))


def _written(case):
    where = " and ".join(map(text.statement, case.get("only-where", [])))
    return text.reply({key: held for key, held in case.items() if key != "only-where"}) + (text.ONLY_WHERE + where if where else "")


def read(line):
    """The cases of an answer whose text this is, and whether they are all there are."""
    parts = line.split(APART)
    is_whole = parts[-1] != OTHERS
    return [_read(part) for part in (parts if is_whole else parts[:-1])], is_whole


def _read(part):
    said, *where = part.split(text.ONLY_WHERE)
    found = text.read_reply(said)
    if where:
        # As text.py reads it, whatever the answer beside it is.
        found["only-where"] = text.read_reply("x = 1 ; no" + text.ONLY_WHERE + where[0])["only-where"]
    return found


def judged(equation, name, line, seed=1):
    """The verdict on an answer, by its text, to an equation solved for `name`."""
    cases, is_whole = read(line)
    first = cases[0]
    others = names(equation) - {name}
    if len(cases) == 1 and (first.get("failed") not in (None, *SENTENCES) or not others):
        return judge.judged(equation, name, first, seed)
    try:
        found = _Answer(equation, name, cases, is_whole, random.Random(seed)).verdict()
    except Unread as error:
        return Verdict("unjudged", (str(error),))
    if len(cases) > 1 or is_whole or found.kind == "false" or first.get("failed") == NOT_DEFINED:
        return found
    # An answer of one case that says there are others is held as well to what an answer of one alone is. One that says it
    # is not known where it holds is not false for holding everywhere it was tried.
    found = judge.judged(equation, name, first, seed)
    return found._replace(kind="right", why=()) if found.why == (judge.SAYS_LESS,) else found


class _Answer:
    """An answer in cases, as it is judged."""

    def __init__(self, equation, name, cases, is_whole, draws):
        self.equation, self.name, self.cases, self.is_whole, self.draws = equation, name, cases, is_whole, draws
        self.others = sorted(names(equation) - {name})
        self.parts = [judge._Case(equation, name, {key: held for key, held in case.items() if key != "only-where"}, draws)
                      for case in cases]
        self.met, self.wrong = [0] * len(cases), []

    def verdict(self):
        for at in self._points():
            self._at(at)
        why = tuple(dict.fromkeys(self.wrong + [one for part in self.parts for one in part.wrong]))
        unread = any(part.unread for part in self.parts)
        return Verdict("false" if why else "right", why, self.met.count(0), False, unread, "")

    def _at(self, at):
        """Holds the answer to the equation at one set of numbers."""
        holds = [index for index, case in enumerate(self.cases) if _is_met(case, at)]
        # One that holds for some numbers and does not say which does not say that it does at these.
        holds = [index for index in holds if not _is_of_some(self.cases[index])] or holds
        if len(holds) > 1:
            self._say("two cases hold together", at)
        if not holds and self.is_whole:
            self._say("left out, and it is not said", at)
        for index in holds:
            self.met[index] += 1
            self._hold(self.cases[index], self.parts[index], at, self.met[index] <= SEARCHED)

    def _say(self, why, at):
        self.wrong.append("%s, at %s" % (why, judge._at_values(at)))

    def _hold(self, case, part, at, is_searched):
        failed = case.get("failed")
        if failed == EVERY or "every-number-except" in case.get("remarks", ()):
            self._every(part, at)
        elif failed == NOT_DEFINED:
            if any(self._solves(z, at) is not None for z in self._numbers()):
                self._say("said to have no value, and it has one", at)
        elif _is_of_some(case):
            self._stand(part, at, None)
        elif all(self._solves(z, at) for z in self._numbers()):
            self._say("every number solves it", at)
        elif failed:
            if is_searched:
                self._stand(part, at, True)
        elif not part.conditional and self._has_none(part, at):
            self._say("a solution listed has no value", at)
        elif is_searched:
            self._stand(part, at, None if part.conditional else True)
        elif not part.conditional and all(abs(number) <= MODERATE for name, number in at.items() if name in self.others):
            self._solve_it(part, at)

    def _stand(self, part, at, is_met):
        """Holds a case to all the solutions there are at the numbers."""
        before = len(part.wrong)
        part._stands(at, is_met)
        part.wrong[before:] = [why if ", at " in why else "%s, at %s" % (why, judge._at_values(at)) for why in part.wrong[before:]]

    def _solve_it(self, part, at):
        """Holds each solution listed to the equation, and nothing else. What cancels to 0 in it is only near 0, and one
        beside a power as large as e⁴⁴⁵ is none until it has the digits for that."""
        at = {**at, ON_AN_EDGE: True}

        def is_none(one):
            try:
                return not self._solves(value(one, {**at, "whole-number": 1}), at)
            except (NoValue, TooLong):
                return False

        def is_none_to_more_digits(one):
            with mp.workdps(truth.FAR):
                return is_none(one)
        if any(is_none(one) and is_none_to_more_digits(one) for one in part.listed):
            self._say("a solution listed is none", at)

    def _has_none(self, part, at):
        for one in part.listed:
            try:
                value(one, {**at, "whole-number": 1})
            except TooLong:
                continue
            except NoValue:
                return True
        return False

    def _numbers(self):
        """Numbers that nothing makes solutions but that every number is one."""
        return [mp.mpc(self.draws.uniform(.2, 5), way * self.draws.uniform(0, 3)) for way in (0, 0, 1, -1)] \
            + [mp.mpc(-self.draws.uniform(.2, 5))]

    def _solves(self, z, at):
        """Whether a number solves the equation, or None where that has no value there."""
        try:
            left, right = truth._sides(self.equation, self.name, z, at)
        except TooLong:
            return False
        except truth.ERRORS:
            return None
        return bool(abs(left - right) <= truth.EQUAL * (bool(at.get(ON_AN_EDGE)) + abs(left) + abs(right)))

    def _every(self, part, at):
        """Every number, but those listed, is said to solve the equation, and at those it is to have no value."""
        for one in part.listed:
            try:
                value(one, at)
                # −7/12 is where (x + 1/3)/0.25 is −1 to the digits there are, and to more.
                if truth.is_blank(self.equation, self.name, one, at) is not True:
                    self._say("left out, and the equation has a value there", at)
            except NoValue:
                self._say("a number left out has no value", at)
        found = [self._solves(z, at) for z in self._numbers()]
        if False in found or True not in found:
            self._say("every number said, and not so", at)

    def _points(self):
        """Sets of numbers for the letters: first some that meet each case, and then the others in no order."""
        stated = [[one for one in case.get("only-where", []) if isinstance(one, list)] for case in self.cases]
        for statements in stated:
            yield from self._meeting(statements)
        others = [at for real, at in judge._sets(self.others) if real] + list(self._plain_ones())
        for statements, part in zip(stated, self.parts):
            others += [_with_equal(statements, at) for at in part._edges([one for one in statements if one[0] != "eq"])]
        others += [at for at, _ in self.parts[0]._bands()]
        self.draws.shuffle(others)
        yield from others

    def _plain(self):
        return {name: self.draws.choice(PLAIN) * self.draws.choice((1, 1, -1)) for name in self.others}

    def _plain_ones(self):
        for name in self.others:
            for number in (0, 1, -1):
                yield {**self._plain(), name: mp.mpf(number)}
            for other in self.others:
                if name < other:
                    for number, way in ((0, 1), (None, 1), (None, -1)):
                        at = self._plain()
                        at[name] = mp.mpf(0) if number == 0 else at[name]
                        yield {**at, other: way * at[name]}
        yield dict.fromkeys(self.others, mp.mpf(0))

    def _meeting(self, statements):
        """Sets of numbers that meet statements, as many as are found."""
        found = 0
        for _ in range(MEETING * TRIES if statements else 0):
            at = _with_equal(statements, self._plain())
            if at is not None and all(_met(one, at) for one in statements):
                found += 1
                yield at
            if found == MEETING:
                return


def _with_equal(statements, at):
    """Numbers with each letter that a statement gives as what it says, or None where that has no value."""
    for relation, left, right in statements:
        if relation != "eq":
            continue
        try:
            last = left if isinstance(left, str) else sorted(names(left) | names(right))[0]
            found = [value(right, at)] if isinstance(left, str) else truth.structural(
                ["eq", left, right], last, {name: number for name, number in at.items() if name != last})[0]
        except (NoValue, Unread):
            found = []
        found = [z.real for z in found if truth.is_real(z)]
        if not found:
            return at
        # What is worked out is as near what it says as the digits there are, as ∛2 + e is; and 0, 3 and 1/4 are what they are.
        is_exact = isinstance(left, str) and not names(right) and mp.isint(found[0] * 2 ** 20)
        at = {**at, last: found[0], ON_AN_EDGE: at.get(ON_AN_EDGE, False) or not is_exact}
    return at


def _is_of_some(case):
    return any(isinstance(one, str) for one in case.get("only-where", ()))


def _is_met(case, at):
    """Whether what a case says of the letters holds, or may where it gives the names alone."""
    return all(_met(one, at) for one in case.get("only-where", ()) if isinstance(one, list))


def _met(one, at):
    relation, left, right = one
    if relation != "eq":
        return judge.met(one, at)
    try:
        left, right = value(left, at), value(right, at)
    except NoValue:
        return False
    return bool(abs(left - right) <= judge.EDGE * (bool(at.get(ON_AN_EDGE)) + abs(left) + abs(right)))


def none(line):
    """The "no solution" that the first case of a reply is, or None: `! no-solution ; only where a ≠ 0 || …` is one."""
    first = line.split(APART)[0].split(" ; ")[0][2:]
    return first if line.startswith("! ") and first in judge.NONE else None


def difference(before, after):
    """What makes one text of an answer another answer than another; or ""."""
    from . import same
    (ones, was_whole), (others, is_whole) = read(before), read(after)
    if len(ones) != len(others):
        return "%d cases and not %d" % (len(others), len(ones))
    found = next(filter(None, map(same.difference, ones, others)), "")
    return found or ("" if was_whole == is_whole else "all there are, now" if is_whole else "said not to be all there are, now")
