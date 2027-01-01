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

A reply that says what its solutions ask of the names is held to that both ways,
at the same sets and at others on the edge of each statement and to each side of
it. Where every statement is met the solutions listed are to be all there are,
each one and each real where the reply lists the real ones; where one is not met
they are not to be. A statement that leaves out values at which they are is too
narrow, which is counted apart. A reply that says nothing of the names is held to
that at the numbers at which the equation divides by 0 at a solution listed too.
Where the names alone are given each solution listed is to be one at some set,
and one of them none at another, and there are to be no others at any set but one
with a name that is 0.
"""

import itertools
import json
import random
import signal
from collections import namedtuple

import mpmath as mp

from . import truth
from .text import listed
from .values import ON_AN_EDGE, WHOLE, NoValue, TooLong, Unread, names, value

NONE = ("no-solution", "no-real-solution")
LARGE = "a solution too large to be held"
MISSING = "a solution is missing"
REAL_ONLY = "real-solutions-only"
SAYS_LESS = "said to hold for some values alone, and the solutions hold at every one tried"
# How far the members of a family are held, and how far it is to reach.
SPAN, HELD, COVERED = 70, 12, 6
# Sets of numbers for the names: real ones, ones found the other way round,
# and more for a solution that holds at none of those, or at none of them where a reply gives the names alone,
# as that of a narrow band does.
SETS, BANDS, WIDER, WIDEST = 10, 6, 60, 600
# How far to each side of the edge of a statement values are tried, and how near
# its two sides are for the values to be on it.
ASIDE, EDGE = mp.mpf(10) ** -3, mp.mpf(10) ** -30
RELATIONS = {"lt": (-1,), "le": (-1, 0), "gt": (1,), "ge": (1, 0), "ne": (-1, 1)}
# The powers of ten a name is drawn between, by itself.
NEAR_ONE, PAST_PI, PAST_ITS_SQUARE = (-.3, .4), (.5, 1), (1, 1.7)
SEED = 20261226
# kind: "refused", "right", "false" or "unjudged". why: the key of a refusal,
# or what is false, one line for each. never: the solutions listed that hold
# at no value tried. off: whether it is false only where a name is not real.
# unread: whether the solutions are the search's alone. narrow: the first values
# at which the solutions hold and a statement of the reply's does not, or "".
Verdict = namedtuple("Verdict", "kind why never off unread narrow", defaults=((), 0, False, False, ""))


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


def timed(equation, name, reply, seconds, judged=judged):
    """The verdict of `judged`, or "unjudged" where it takes more than `seconds` of the processor's time."""
    return within(seconds, lambda: judged(equation, name, reply), Verdict("unjudged", ("out of time",)))


def within(seconds, work, otherwise):
    """What `work` returns, or `otherwise` where it takes more than `seconds` of the processor's time.
    The timer fires again each second after, in case one is lost in code that lets no exception out, so
    it can fire as the verdict is handed back, or as the timer is being stopped: that is caught too."""
    try:
        try:
            signal.setitimer(signal.ITIMER_PROF, seconds, 1)
            return work()
        finally:
            signal.setitimer(signal.ITIMER_PROF, 0)
    except OutOfTime:
        signal.setitimer(signal.ITIMER_PROF, 0)
        return otherwise


def _signed(draws, low, high):
    return mp.mpf(draws.choice((1, -1)) * 10 ** draws.uniform(low, high))


def _sets(others):
    """Numbers for the names: four sets above 0, small and large, and six of
    both signs; one of numbers that are not real; and for each name by itself,
    beside others above 0, one of each sign near 1, one of each past π, where a
    root is of a number below 0 and an angle is past what an inverse gives, and
    one of each about π² or past it, where its square root is."""
    draws = random.Random(SEED)
    for index in range(SETS):
        low, high = [(0, 1), (0, .8), (.5, 1), (-1.2, -.2)][index] if index < 4 else (-.6, 1)
        yield True, {name: abs(_signed(draws, low, high)) if index < 4 else _signed(draws, low, high)
                     for name in others}
    yield False, {name: mp.mpc(draws.uniform(-3, 3), draws.uniform(.4, 4)) for name in others}
    for name in others:
        for sign, (low, high) in itertools.product((1, -1), (NEAR_ONE, PAST_PI, PAST_ITS_SQUARE)):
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
        # What it says its solutions ask of the names, whether they held and
        # did not at some values, and values it leaves out at which they do; and
        # whether one of them was not told to hold or not at the last values.
        self.only_where, self.seen, self.narrow = reply.get("only-where", []), set(), ""
        self.is_on_an_edge, self.is_untold = False, False

    def verdict(self):
        if self.failed == "every-number" or self.remark == "every-number-except":
            self._every_number()
            return self._found(0)
        if self.only_where:
            self._where()
            return self._found(0)
        for real, at in _sets(self.others) if self.others else [(True, {})]:
            self._at(at, self.wrong if real else self.off, real)
        for at, solution in self._bands():
            self._hold(at, [solution], self.wrong, "in a band of values")
        never = 0
        if self.others and not self.conditional and any(
                unknown and not held for unknown, held in zip(self.unknown, self.held)):
            self.wrong.append("a solution listed has no value the equation has one at")
        if self.others and not (self.failed or self.remark):
            # It says nothing of the names, and so holds where the equation divides by 0 at a solution too.
            for at in self._edges(()):
                self._stands(at, True)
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
        return Verdict("false" if self.wrong else "right", why, never, bool(self.off and not self.wrong), self.unread,
                       "" if self.wrong else self.narrow)

    def _where(self):
        """Holds the reply to what it says its solutions ask of the names."""
        named = isinstance(self.only_where[0], str)
        sets = [at for real, at in _sets(self.others) if real] + [at for at, _ in self._bands()]
        sets += [{**{other: abs(_signed(self.draws, *NEAR_ONE)) for other in self.others}, name: mp.mpf(0)}
                 for name in self.others]
        for at in sets + list(self._edges(() if named else self.only_where)):
            meets = None if named else all(met(one, at) for one in self.only_where)
            holds = self._stands(at, meets)
            self.seen.add(holds and meets is not False)
            if named:
                self._each_held(at)
            elif holds and not meets and not self.is_untold:
                self.narrow = self.narrow or _at_values(at)
        draws = random.Random(SEED)
        for _ in range(WIDEST if named else WIDER):
            if (all(self.held) and False in self.seen) if named else True in self.seen:
                break
            at, wrong = {name: _signed(draws, -2, 2.5) for name in self.others}, []
            if (named or all(met(one, at) for one in self.only_where)) and self._given(at, wrong):
                self.seen.add(not wrong and all(truth.solves(
                    self.equation, self.name, truth.snapped(value(one, at)), at) for one in self.listed))
            if named:
                self._each_held(at)
        if named and not all(self.held):
            self.wrong.append("a solution listed holds at no value tried")
        if not named and True not in self.seen:
            self.wrong.append("the solutions listed hold together at no value tried")
        if named and False not in self.seen:
            self.wrong.append(SAYS_LESS)

    def _stands(self, at, meets):
        """Whether the solutions listed are all there are at these numbers, each one and real where the reply
        lists the real ones. What is not so is put in what is wrong where the reply says that they are
        (`meets`) and each has a value; and where it gives the names alone (None), which say that one listed may
        be none and not that there are others, a solution that is missing is."""
        self.is_on_an_edge, self.is_untold, wrong = at.get(ON_AN_EDGE, False), False, []
        self._at(at, wrong, True)
        given = self._given(at, wrong)
        if given and not wrong and self._are_beside(at):
            wrong.append("numbers beside a solution listed are solutions too")
        blank = {truth.is_blank(self.equation, self.name, one, at) for one in self.listed} if given and not wrong else ()
        if True in blank:
            wrong.append("the equation has no value at a solution listed")
        self.is_on_an_edge = False
        if given and meets is not False:
            self.wrong += ["%s, at %s" % (why, _at_values(at)) for why in wrong
                           if meets or why.startswith(MISSING) and all(at.values())]
        return given and not wrong and None not in blank

    def _each_held(self, at):
        """Notes which solutions listed hold at these numbers, each by itself, as ln a and ln(−a) are both
        given of e^(2x) = a², and one of them holds at each value of a."""
        for index, one in enumerate(self.listed):
            try:
                z = truth.snapped(value(one, at))
            except NoValue:
                continue
            if (truth.is_real(z) or not self.real_only) and truth.solves(self.equation, self.name, z, at):
                self.held[index] = True

    def _given(self, at, wrong):
        """Whether each solution listed has a value at these numbers, is real where
        the reply lists the real ones, and is no number the equation divides by 0
        at; what is not so of one that has a value is put in `wrong`."""
        for one in self.listed:
            try:
                z = truth.snapped(value(one, at))
            except NoValue:
                return False
            if self.real_only and not truth.is_real(z):
                wrong.append("a solution listed is not real: %s" % _shown(z))
            if truth.divides(self.equation, self.name, one, at):
                wrong.append("the equation divides by 0 at a solution listed: %s" % _shown(z))
        return True

    def _are_beside(self, at):
        """Whether numbers beside a solution listed are solutions too, as every number is of a·x = 0
        where a is 0, and those between 0 and a are of |x| + |x − a| = a: it is not all there are. They
        are nearer than the values beside an edge are to it, which may be solutions themselves."""
        return any(truth.is_level(self.equation, self.name, z + by * (1 + abs(z)), at)
                   for z in (truth.snapped(value(one, at)) for one in self.listed) for by in (ASIDE / 7, -ASIDE / 7))

    def _edges(self, statements):
        """Sets of numbers on the edge of each of some statements, and of what
        the equation divides by being 0 at a solution listed, and a little to each
        side of it: every name but one is drawn, and it is solved for that."""
        pairs = [pair for one in statements for pair in _sides(one)]
        pairs += [(_put(under, self.name, one), 0) for under in _divided_by(self.equation) for one in self.listed]
        for left, right in pairs:
            for last in sorted(names(left) | names(right)):
                at = {name: abs(_signed(self.draws, *NEAR_ONE)) for name in self.others if name != last}
                try:
                    found, *_ = truth.structural(["eq", left, right], last, at)
                except Unread:
                    found = [truth.settled(["eq", left, right], last, mp.mpf(start), at) for start in (1, -2, 5)]
                for z in [z.real for z in found if z is not None and truth.is_real(z)][:2]:
                    yield {**at, last: z, ON_AN_EDGE: True}
                    for by in (ASIDE, -ASIDE):
                        yield {**at, last: z + by * (1 + abs(z))}

    def _at(self, at, wrong, real):
        """Holds the reply to every solution at one set of numbers."""
        found = truth.truth(self.equation, self.name, at, self.draws)
        self.unread = self.unread or not found.read and bool(found.solutions)
        self.large = self.large or found.large
        wanted = [z for z in found.solutions if not (at.get(ON_AN_EDGE) and self._is_beside_none(z, at))]
        if self.real_only or self.family:
            wanted = [z for z in wanted if truth.is_real(z)] if real else []
        self._hold(at, wanted, wrong, "")
        if found.endless and real and not (self.failed or self.real_only or self.partly or self.family):
            wrong.append("given as every solution, and they have no end")

    def _is_beside_none(self, z, at):
        """Whether the equation divides by 0 at a number, but for the last digits of one found by Newton's method on an
        edge: 0/(x + p) has no value at −p, and is 0 at 10⁻³⁸ from it. Of two solutions that are one, as x²/x = 0 has at
        0, half the digits are found."""
        try:
            return any(abs(value(under, {**at, self.name: z})) <= mp.sqrt(EDGE) * (1 + abs(z)) for under in _divided_by(self.equation))
        except (NoValue, Unread):
            return False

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
            # Of a root of a high power, as 0 is of cosh x³ = 1, the digits of an edge give few.
            if not any(truth.near(z, other) or self.is_on_an_edge and abs(z - other) <= ASIDE ** 2 for other in given):
                wrong.append(" ".join(["%s: %s" % (MISSING, _shown(z)), where]).strip())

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
            self.is_untold = self.is_untold or solves is None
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
        if self.is_on_an_edge and truth.holds(self.equation, self.name, z, at):
            # Two solutions may be one there, and no step of Newton's method leads to such a one.
            return True
        if not self.near and truth.solves(self.equation, self.name, z, at):
            return True
        least = mp.mpf(10) ** (-25 if self.near else -30) * (1 + abs(z))
        if any(abs(z - other) <= least for other in wanted):
            return True
        better = truth.settled(self.equation, self.name, z, at)
        if better is not None and abs(better - z) <= least:
            return True
        return False if self.near or self.is_on_an_edge else truth.solves_exactly(self.equation, self.name, one, at)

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
                # What is near 0 and not real is none once it is taken for real, as m is in 3^(m·e^(x³)) = −2.
                if truth.solves(self.equation, self.name, solution, at) \
                        and not truth.holds(self.equation, self.name, solution * mp.mpf("1.01"), at):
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


def _divided_by(part):
    """What a structure divides by, and what it has to a power below 0, each once."""
    found = []
    if isinstance(part, list):
        for under in part[1:]:
            found += [one for one in _divided_by(under) if one not in found]
        below = part[0] == "div" or part[0] == "pow" and (value(part[2], {}) if not names(part[2]) else mp.mpc(1)).real < 0
        under = part[2 if part[0] == "div" else 1] if below else None
        found += [under] if below and names(under) and under not in found else []
    return found


def _put(part, name, one):
    """A structure with another in place of a name."""
    return one if part == name else [part[0]] + [_put(each, name, one) for each in part[1:]] if isinstance(part, list) else part


def _sides(one):
    """The two sides of a statement, and of a chain those of each of its two."""
    relation, left, right = one
    if isinstance(left, list) and left[0] in RELATIONS:
        return [(left[1], left[2]), (left[2], right)]
    return [(left, right)]


def met(one, at):
    """Whether a statement holds at numbers for its names: not where a side has no value or is not real,
    but that a number that is not real is another than one that is. Only on an edge is one near 0 taken as 0."""
    relation, left, right = one
    if isinstance(left, list) and left[0] in RELATIONS:
        return met(left, at) and met([relation, left[2], right], at)
    try:
        left, right = value(left, at), value(right, at)
    except NoValue:
        return False
    apart = left - right
    if abs(apart) <= EDGE * (bool(at.get(ON_AN_EDGE)) + abs(left) + abs(right)):
        return 0 in RELATIONS[relation]
    if not truth.is_real(apart):
        return relation == "ne"
    return (1 if apart.real > 0 else -1) in RELATIONS[relation]


def _at_values(at):
    return ", ".join("%s = %s" % (name, mp.nstr(mp.mpf(mp.re(number)), 6)) for name, number in at.items() if name != ON_AN_EDGE)


def _shown(z):
    return mp.nstr(mp.mpc(z).real if truth.is_real(mp.mpc(z)) else z, 8)


def line(verdict):
    """A verdict as one line, as run.py passes it on."""
    return json.dumps(verdict)


def verdict(text):
    kind, why, *rest = json.loads(text)
    return Verdict(kind, tuple(why), *rest)
