"""Whether a reply to an equation is right, a refusal or false, by the
solutions `truth.py` finds and none of the engine's code.

An equation with other names is judged with numbers for them: at sets of real
numbers of all sizes and both signs, and at sets found the other way round,
where the variable and all names but one are drawn and the equation is solved
for the last, so that a solution there is only for a narrow band of values is
reached. At each a solution that is not listed is missing, unless the reply
says that others are not listed, and one that is listed and is none is false,
unless the reply says where it is none. Such a solution is to hold at one set
at least: one that never does is counted, and a reply that lists no other is
false. What fails only where a name is not a real number is told apart.
"""

import itertools
import json
import random
import signal
from collections import namedtuple

import mpmath as mp

from . import truth
from .text import listed
from .values import WHOLE, NoValue, TooLong, Unread, names, value

NONE = ("no-solution", "no-real-solution")
LARGE = "a solution too large to be held"
REAL_ONLY = "real-solutions-only"
# How far the members of a family are held, and how far it is to reach.
SPAN, HELD, COVERED = 70, 12, 6
# Sets of numbers for the names: real ones, ones found the other way round,
# and more for a solution that holds at none of those.
SETS, BANDS, WIDER = 10, 6, 60
# The powers of ten a name is drawn between, by itself.
NEAR_ONE, PAST_PI = (-.3, .4), (.5, 1)
SEED = 20261226
# kind: "refused", "right", "false" or "unjudged". why: the key of a refusal,
# or what is false, one line for each. never: the solutions listed that hold
# at no value tried. off: whether it is false only where a name is not real.
# unread: whether the solutions are the search's alone.
Verdict = namedtuple("Verdict", "kind why never off unread", defaults=((), 0, False, False))


def judged(equation, name, reply, seed=1):
    """The verdict on the bridge's `reply`, decoded, to an equation solved for
    `name`."""
    failed = reply.get("failed")
    if failed and failed not in NONE + ("every-number",):
        return Verdict("refused", (failed,))
    try:
        return _Case(equation, name, reply, random.Random(seed)).verdict()
    except Unread as error:
        return Verdict("unjudged", (str(error),))


class OutOfTime(Exception):
    """A verdict takes too long."""


def stop(*_):
    """What the timer of `timed` is to call."""
    raise OutOfTime


def timed(equation, name, reply, seconds):
    """The verdict of `judged`, or "unjudged" where it takes more than `seconds` of the processor's time.
    The timer fires again each second after, in case one is lost in code that lets no exception out, so
    it can fire as the verdict is handed back, or as the timer is being stopped: that is caught too, and
    the verdict is then "unjudged"."""
    try:
        try:
            signal.setitimer(signal.ITIMER_PROF, seconds, 1)
            return judged(equation, name, reply)
        finally:
            signal.setitimer(signal.ITIMER_PROF, 0)
    except OutOfTime:
        signal.setitimer(signal.ITIMER_PROF, 0)
        return Verdict("unjudged", ("out of time",))


def _signed(draws, low, high):
    return mp.mpf(draws.choice((1, -1)) * 10 ** draws.uniform(low, high))


def _sets(others):
    """Numbers for the names: four sets above 0, small and large, and six of
    both signs; one of numbers that are not real; and for each name by itself,
    beside others above 0, one of each sign near 1 and one of each past π, where
    a root is of a number below 0 and an angle is past what an inverse gives."""
    draws = random.Random(SEED)
    for index in range(SETS):
        low, high = [(0, 1), (0, .8), (.5, 1), (-1.2, -.2)][index] if index < 4 else (-.6, 1)
        yield True, {name: abs(_signed(draws, low, high)) if index < 4 else _signed(draws, low, high)
                     for name in others}
    yield False, {name: mp.mpc(draws.uniform(-3, 3), draws.uniform(.4, 4)) for name in others}
    for name in others:
        for sign, (low, high) in itertools.product((1, -1), (NEAR_ONE, PAST_PI)):
            yield True, {**{other: abs(_signed(draws, *NEAR_ONE)) for other in others},
                         name: sign * abs(_signed(draws, low, high))}


class _Case:
    """A reply that is no refusal, as it is judged."""

    def __init__(self, equation, name, reply, draws):
        self.equation, self.name, self.draws = equation, name, draws
        self.others = sorted((names(equation) - {name}))
        self.failed, self.remark = reply.get("failed"), " ".join(reply.get("remarks", []))
        self.listed, self.near = [], False
        if not self.failed:
            form = reply["forms"][0]
            self.listed, self.near = [one[2] for one in listed(form["expression"])], form["approximate"]
        self.family = self.remark.startswith("any-whole-number")
        self.real_only = REAL_ONLY in self.remark or self.failed == "no-real-solution"
        self.partly = "others-are-not-listed" in self.remark
        # With no other name there is no value to say it of.
        self.conditional = "not-where" in self.remark and bool(self.others)
        # What it says a solution is none of: what divides by 0, and what needs a
        # square root to be negative.
        self.divides, self.negative = "divides-by-zero" in self.remark, "root-is-negative" in self.remark
        # Of each solution listed, whether it held at a set of real numbers, and
        # whether the equation had no value at it at one.
        self.held, self.unknown = [False] * len(self.listed), [False] * len(self.listed)
        self.wrong, self.off, self.unread, self.large = [], [], False, False

    def verdict(self):
        if self.failed == "every-number" or self.remark == "every-number-except":
            self._every_number()
            return self._found(0)
        for real, at in _sets(self.others) if self.others else [(True, {})]:
            self._at(at, self.wrong if real else self.off, real)
        for at, solution in self._bands():
            self._hold(at, [solution], self.wrong, "in a band of values")
        never = 0
        if self.others and not self.conditional and any(
                unknown and not held for unknown, held in zip(self.unknown, self.held)):
            self.wrong.append("a solution listed has no value the equation has one at")
        if self.conditional and not self.family:
            self._wider()
            never = self.held.count(False)
            if never == len(self.held):
                self.wrong.append("no solution listed holds at any value tried")
        return self._found(never)

    def _found(self, never):
        if self.large and not (self.wrong or self.others or self.partly):
            raise Unread(LARGE)
        why = tuple(dict.fromkeys(self.wrong or self.off))
        return Verdict("false" if self.wrong else "right", why, never, bool(self.off and not self.wrong), self.unread)

    def _at(self, at, wrong, real):
        """Holds the reply to every solution at one set of numbers."""
        found = truth.truth(self.equation, self.name, at, self.draws)
        self.unread = self.unread or not found.read and bool(found.solutions)
        self.large = self.large or found.large
        wanted = found.solutions
        if self.real_only or self.family:
            wanted = [z for z in wanted if truth.is_real(z)] if real else []
        self._hold(at, wanted, wrong, "")
        if found.endless and real and not (self.failed or self.real_only or self.partly or self.family):
            wrong.append("given as every solution, and they have no end")

    def _hold(self, at, wanted, wrong, where):
        if self.failed:
            if wanted:
                wrong.append(" ".join(["%s said, and there is %s" % (self.failed, _shown(wanted[0])), where]).strip())
            return
        given = self._members(at, wanted, wrong) if self.family else self._numbers(at, wanted, wrong)
        if self.partly:
            return
        for z in wanted:
            if self.family and abs(z) > COVERED:
                continue
            if not any(truth.near(z, other) for other in given):
                wrong.append(" ".join(["a solution is missing: %s" % _shown(z), where]).strip())

    def _numbers(self, at, wanted, wrong):
        """The solutions listed, as numbers, and which hold there."""
        given = []
        for index, one in enumerate(self.listed):
            try:
                z = truth.snapped(value(one, at))
            except TooLong:
                if not self.others:
                    self.large = True
                continue
            except NoValue:
                if not self.others:
                    wrong.append("a solution listed has no value")
                continue
            given.append(z)
            solves = self._solves(z, one, at, wanted)
            if all(truth.is_real(mp.mpc(number)) for number in at.values()):
                self.held[index] = self.held[index] or bool(solves)
                self.unknown[index] = self.unknown[index] or solves is None
            if solves is False or solves is None and not self.others:
                self._is_none(z, one, at, wrong)
        return given

    def _members(self, at, wanted, wrong):
        """The members of the families listed that are not far, as numbers."""
        given = []
        for one in self.listed:
            for whole in range(-SPAN, SPAN + 1):
                if whole == 0 and "except-zero" in self.remark:
                    continue
                try:
                    z = truth.snapped(value(one, {**at, WHOLE: whole}))
                except NoValue:
                    continue
                if abs(z) <= HELD:
                    given.append(z)
                    if not self._solves(z, one, {**at, WHOLE: whole}, wanted):
                        self._is_none(z, one, {**at, WHOLE: whole}, wrong)
        return given

    def _is_none(self, z, one, at, wrong):
        """A solution listed is none at these numbers: false, but where the
        reply says so of what divides by 0, or of what needs a square root to be
        negative, and that is why."""
        if self.conditional:
            if self.divides and truth.divides(self.equation, self.name, one, at):
                return
            if self.negative and truth.solves_with_minus(self.equation, self.name, z, at):
                return
            wrong.append("a solution listed is none, and not for what is said of it: %s" % _shown(z))
        else:
            wrong.append("a solution listed is none: %s" % _shown(z))

    def _solves(self, z, one, at, wanted):
        """Whether a solution given, `z` as a number and `one` as a structure, is
        one: exactly, or as the decimal of one to the digits a decimal is given
        with. None where the equation has no value at it."""
        if not self.near and truth.solves(self.equation, self.name, z, at):
            return True
        least = mp.mpf(10) ** (-25 if self.near else -30) * (1 + abs(z))
        if any(abs(z - other) <= least for other in wanted):
            return True
        better = truth.settled(self.equation, self.name, z, at)
        if better is not None and abs(better - z) <= least:
            return True
        return False if self.near else truth.solves_exactly(self.equation, self.name, one, at)

    def _bands(self):
        """Sets of numbers found from a solution: the variable and all the
        other names but one are drawn, and the equation is solved for it. Values
        at which numbers beside the solution are solutions too, as a = 0 in
        a·x = 0, are one point and no band, and are passed over."""
        for index in range(BANDS if self.others else 0):
            last = self.others[index % len(self.others)]
            # Above 0 more often than not, where more functions are real.
            solution = _signed(self.draws, -.7, 1.3)
            solution = abs(solution) if index % 3 else solution
            at = {name: abs(_signed(self.draws, -.7, 1.3)) if index % 2 else _signed(self.draws, -.7, 1.3)
                  for name in self.others if name != last}
            try:
                found, *_ = truth.structural(self.equation, last, {**at, self.name: solution})
            except Unread:
                found = [truth.settled(self.equation, last, mp.mpf(start), {**at, self.name: solution})
                     for start in (1, -2, 5)]
            for z in [z for z in found if z is not None and truth.is_real(z) and abs(z) < 1e6][:2]:
                at[last] = z.real
                if not truth.holds(self.equation, self.name, solution * mp.mpf("1.01"), at):
                    yield dict(at), mp.mpc(solution)

    def _wider(self):
        """Asks more sets of numbers of each solution that holds at none yet."""
        draws = random.Random(SEED)
        for index, one in enumerate(self.listed):
            for _ in range(0 if self.held[index] else WIDER):
                at = {name: _signed(draws, -2, 2.5) for name in self.others}
                try:
                    z = truth.snapped(value(one, at))
                except NoValue:
                    continue
                if truth.solves(self.equation, self.name, z, at):
                    self.held[index] = True
                    break

    def _every_number(self):
        """Every number, but any the reply lists, solves the equation."""
        for _, at in _sets(self.others) if self.others else [(True, {})]:
            left_out = [value(one, at) for one in self.listed]
            for z in left_out:
                if truth.solves(self.equation, self.name, z, at):
                    self.wrong.append("left out, and it is a solution: %s" % _shown(z))
            for index in range(6):
                z = mp.mpc(self.draws.uniform(-5, 5), self.draws.uniform(-5, 5) if index % 2 else 0)
                if not truth.solves(self.equation, self.name, z, at):
                    self.wrong.append("every number said, and not %s" % _shown(z))
                    break


def _shown(z):
    return mp.nstr(mp.mpc(z).real if truth.is_real(mp.mpc(z)) else z, 8)


def line(verdict):
    """A verdict as one line, as run.py passes it on."""
    return json.dumps(verdict)


def verdict(text):
    kind, why, *rest = json.loads(text)
    return Verdict(kind, tuple(why), *rest)
