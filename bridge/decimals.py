"""The decimal of a number, with no digit in it that is not right.

SymPy works a number out to the digits asked for and gives what it has: for
cosh 400.5 − sinh 400.5, whose terms are the same for 174 digits, that is
what rounding left, and for ln(1 + 10⁻⁵⁰) it is 0. What it then makes of
such a part it gives as if the part were known: tanh(cosh 600 − sinh 600),
which is 10⁻²⁶¹, comes out as −1. So nothing here is given on one working,
and no part of a number is used on one.

The rule is one, and it is held of every node of the number: each number in
it that is made of other numbers, and whatever is worked out whole, as an
integral is (`_nodes`). A node is worked out to one count of digits and
again to more, each working apart from the other, and

- a part of it, real or imaginary, is shown to the digits the two workings
  agree on, less SPARE, and to no more than SymPy says either holds, as it
  says of an integral it could not work out well;
- a node no digit of which is shown is used only where it is shown to be
  exactly 0 (below), and is then 0 in what holds it. Otherwise the two
  workings show nothing of the number;
- a part that is 0 in both workings beside a part that is shown is taken
  for 0: of a real number SymPy works out no imaginary part at all. A part
  that is not 0 in them and of which no digit is shown is taken for 0 only
  where it is small and shown to be 0: SymPy knows the node to be real, or
  imaginary, or the part itself is shown to be exactly 0 (`_is_zero_part`);
- a node that both workings make the same number may be exact, or lost
  alike in both: tanh 5000 is 1 in each, and so is 1 + 10⁻³³⁰⁰ read as a
  float. Two workings that are given the same number cannot show what
  turns on the digits neither holds. So each such node, and each fraction
  that both read as one float that it is not, is moved by one in the last
  digit of the lower working, and every node that holds one is worked out
  a third time from what was moved (`_moved`). Where a third working does
  not agree with the second, the node is not shown: (1 + 10⁻³³⁰⁰) to the
  power 10³³⁰⁰ + ½, which every working makes 1 and which is e, is not
  given, and e to the power tanh 5000 is.

The number itself is its last node, and is given to the digits shown of it,
rounded once, in decimal, and to no more than were asked for, where FEWEST
or more are shown. ≈ 0 is never said: a number shown to be 0 is an exact 0,
and one that is neither shown to be 0 nor told from it has no decimal, as
could-not-do-this says. A working with no finite value, as atanh has none
where the digits do not tell its argument from 1, shows nothing, and the
number has no value only if its last working has none.

Workings go on, each to twice the digits of the one before and the first
to DIGITS more than are asked for, until every digit asked for is shown or
the next would pass MOST digits or MOST_WORK, which counts every node and
counts one that is dear, a function not in CHEAP, DEAR times. A number
that holds a dear node has two workings first that cost little, to
NEAR_DIGITS more than are asked for. A number that holds an integral, a
sum or a product left undone has those two and no more, each of those
worked out once to each and standing as that working in the nodes above
it, and is given once FEWEST digits are shown. Of an infinite sum or
product the second is not SymPy's (sums.py): SymPy's own stops at the
first term that is 0 to 3 digits, whatever digits it is asked for, so two
workings of its own agree on a sum that is wrong from the eighth digit.

Shown to be exactly 0 (`_is_shown_zero`) is: it expands to 0, as it
stands, or with its functions written as powers of e, or with its
logarithms joined, or with its nested roots undone. Each step is bounded:
nothing of more than LARGEST operations is tried, counted as it is once
its functions are written as powers of e (a sine nested 9 deep is 6,000),
nothing is expanded to more than MOST_TERMS terms, and SymPy is not asked
to simplify, which has no bound. It is asked only of a node that is small in the last working,
so a step that holds only on one branch of a logarithm is not taken
against a value that is seen.

What this does not see:

- a part that every working makes exactly 0 beside a part that is given,
  where nothing below it was the same in both workings. A function at the
  edge of where it is real can make one that is the square root of what
  the workings leave unseen: 10⁻⁵⁰ of the part beside it where 30 digits
  are asked for, and 10⁻²¹ where the number holds a dear node;
- what SymPy works out wrongly in the same way to any digits, from
  numbers that were not the same in both workings;
- of an integral worked out numerically, what lies between the points it
  is worked out at; and of an infinite sum or product, what SymPy's way
  and the other get wrong alike, as both sum short one whose terms run out
  and come back much later (sums.py). The two ways are held to the same
  SPARE digits as two workings of one way: that margin rests on their
  differing where either is wrong;
- a cancellation deeper than the workings go: a number left by terms more
  than MOST digits larger, or fewer where MOST_WORK is reached first, has
  no decimal.
"""

import sympy

from . import coding, sums
from .sentences import Failed

# The digits a first working has past those asked for.
DIGITS = 20
# The digits two workings must agree on past those that are given.
SPARE = 3
# The fewest digits a part is given to.
FEWEST = 15
# The most digits a working is to.
MOST = 3200
# What SymPy has left undone and works out numerically, and the digits each
# of its two workings has past those asked for: a product worked out to 50
# digits takes ten times as long as to 30. A number that holds a function
# that is dear has its first two workings to the same.
UNDONE = (sympy.Integral, sympy.Sum, sympy.Product)
NEAR_DIGITS = (5, 13)
# The functions that cost little to work out to thousands of digits. Any
# other is dear: the gamma function's first working to 1000 digits takes
# seconds.
CHEAP = (sympy.exp, sympy.log, sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.sec, sympy.csc,
         sympy.asin, sympy.acos, sympy.atan, sympy.acot, sympy.asec, sympy.acsc, sympy.atan2,
         sympy.sinh, sympy.cosh, sympy.tanh, sympy.coth, sympy.sech, sympy.csch,
         sympy.asinh, sympy.acosh, sympy.atanh, sympy.acoth,
         sympy.Abs, sympy.sign, sympy.re, sympy.im, sympy.conjugate, sympy.arg, sympy.erf, sympy.erfc, sympy.besselj)
# The work the workings of one number may come to, a working to n digits
# counted as n² for each node and as DEAR times that for each dear one. It
# lets a number of 140 nodes be worked out to MOST digits, and one that
# holds one gamma function to 400 and not to 800.
MOST_WORK = 2_000_000_000
DEAR = 4000
# The most operations in what is tried for an exact 0, counted as it is
# once its functions are written as powers of e, and the most terms it may
# be expanded to. TWOFOLD and FOURFOLD are the functions written with what
# they are of twice over and four times.
LARGEST = 400
MOST_TERMS = 2000
TWOFOLD = (sympy.sin, sympy.cos, sympy.sec, sympy.csc, sympy.sinh, sympy.cosh, sympy.sech, sympy.csch)
FOURFOLD = (sympy.tan, sympy.cot, sympy.tanh, sympy.coth)
# The most bits, about, in a power of a complex number whose parts are
# rational, worked out for those of the power.
MOST_BITS = 100_000
# The most digits of a working that a number's sign is told from.
SIGN_MOST = 300
# The largest power of 10 a decimal is read from its digits with.
WRITTEN = 100_000
# The digits SymPy isolates a root of a polynomial to before Newton's method
# takes it further, and how near that the root it settles on is to be.
START = 15
NEAR_START = sympy.Rational(1, 10**10)


def workings():
    """What several numbers without a sum or a product in them, worked out
    to one count of digits, keep of their workings for one another: an
    integral that is in more than one is worked out once."""
    return _Workings(None)


def decimal(value, digits, kept=None):
    """The decimal of `value`, a number, to `digits` significant digits or
    to as many of them as are shown: a float, a float and one times i, or
    an exact 0 where `value` is shown to be 0. Failed where it has no finite
    value, or none that is shown. `kept` is what `workings` gives."""
    enough = min(digits, FEWEST) if value.has(*UNDONE) else digits
    counts = list(_workings(value, digits))
    workings = kept or _Workings(counts[1] if value.has(sympy.Sum, sympy.Product) else None)
    told, high = None, counts[1]
    for low, high in zip(counts, counts[1:]):
        value, told = _shown(value, low, high, workings)
        if value.is_Rational:
            return _exactly(value, digits)
        if told is not None and all(found is None or found >= enough for found in told):
            break
    last, why = workings.of(value, high)
    if why:
        raise Failed(why)
    if told is None or any(found is not None and found < FEWEST for found in told):
        raise Failed("could-not-do-this")
    real, imaginary = (sympy.S.Zero if found is None else _rounded(part, min(found, digits))
                       for part, found in zip(last, told))
    return real + imaginary * sympy.I


def rational_parts(value):
    """The number `value` as a + bi, where a and b are shown to be rational:
    a decimal of it would round nothing. None for any other, and for one
    whose parts are not shown to be. It is never read from digits: 2 to 30
    digits need not be 2. The parts are worked out by arithmetic alone, of
    `value` as it stands and then expanded, within the bounds an exact 0 is
    looked for in: so (1 + i)(2 + i)/5 is 1/5 + 3i/5, and
    (√2 + i)(√2 − i) is 3. One with a root in it that is only isolated is
    taken as it stands: to expand e to such a root, SymPy works out the
    root over and over, for 3 s."""
    if value.is_Rational:
        return value
    parts = _rational_pair(value)
    if parts is None and not value.has(Isolated, *UNDONE) and size_written(value) <= LARGEST and _spread(value) <= MOST_TERMS:
        parts = _rational_pair(_expanded(value))
    return None if parts is None else parts[0] + parts[1] * sympy.I


def _rational_pair(value):
    """The real and the imaginary part of a number made of rational numbers
    and i by sums, products and whole powers alone; None for any other."""
    if value.is_Rational:
        return value, sympy.S.Zero
    if value is sympy.I:
        return sympy.S.Zero, sympy.S.One
    if value.is_Pow and value.exp.is_Integer:
        base = _rational_pair(value.base)
        return None if base is None else _to_a_power(base, int(value.exp))
    if not (value.is_Add or value.is_Mul):
        return None
    made = (sympy.S.Zero, sympy.S.Zero) if value.is_Add else (sympy.S.One, sympy.S.Zero)
    for part in value.args:
        pair = _rational_pair(part)
        if pair is None:
            return None
        made = (made[0] + pair[0], made[1] + pair[1]) if value.is_Add else _times(made, pair)
    return made


def _times(one, other):
    return one[0] * other[0] - one[1] * other[1], one[0] * other[1] + one[1] * other[0]


def _to_a_power(base, power):
    """The pair `base` to a whole power, or None where that is past
    MOST_BITS or is 0 to one below 0."""
    if sum(part.p.bit_length() + part.q.bit_length() for part in base) * abs(power) > MOST_BITS:
        return None
    if power < 0:
        size = base[0] ** 2 + base[1] ** 2
        if size == 0:
            return None
        base = base[0] / size, -base[1] / size
    made = sympy.S.One, sympy.S.Zero
    for bit in bin(abs(power))[2:]:
        made = _times(made, made)
        if bit == "1":
            made = _times(made, base)
    return made


def _float(fraction, digits):
    """A fraction as a float of `digits` digits, from its numerator and
    its denominator. `sympy.Float` reads a whole number through its text,
    and the interpreter turns none of more than 4,300 digits into text:
    2 to the power 100000 has 30,103."""
    precision = sympy.Float(1, digits)._prec
    return sympy.Float._new(fraction._as_mpf_val(precision), precision, zero=False)


def _shown(value, low, high, workings):
    """`value` with each node of it that is shown to be 0 as 0, and what
    `_pair` then gives of it, which is nothing of a fraction: a node shown
    to be 0 is 0 in what holds it, and the pair is worked again."""
    if value.is_Rational:
        return value, None
    told = _pair(value, low, high, workings)
    while isinstance(told, sympy.Basic):
        value = value.xreplace({told: sympy.S.Zero})
        if value.is_Rational:
            return value, None
        told = _pair(value, low, high, workings)
    return value, told


def sign(value):
    """1 or −1 where `value`, a number, is shown to be a real number above
    0 or below it, 0 where it is shown not to be real or to be 0, and None
    where none of those is shown; and whether the workings ran to their
    end, which they do not where SymPy fails at one. It is what two
    workings show FEWEST digits of by the rule above, every node held to
    it: a real part with no imaginary part, or an imaginary part. The
    workings are to FEWEST digits and DIGITS more and to twice that, and
    each pair to twice the last while none passes SIGN_MOST."""
    try:
        return _sign(value), True
    except RecursionError:
        # The stack was nearly full when this was asked. SymPy was stopped
        # partway, and what it has half done is not to be gone on with:
        # the request ends, and its state is put back.
        raise
    except Exception:  # noqa: BLE001 - SymPy asks this while it works, and is to go on
        # A number SymPy cannot work out in decimals shows nothing.
        return None, False


def _sign(value):
    counts, workings = [FEWEST + DIGITS], _Workings(None)
    while counts[-1] * 2 <= SIGN_MOST:
        counts.append(counts[-1] * 2)
    for low, high in zip(counts, counts[1:]):
        value, told = _shown(value, low, high, workings)
        if value.is_Rational:
            return 1 if value > 0 else -1 if value < 0 else 0
        if told is None:
            continue
        real, imaginary = told
        if imaginary is not None and imaginary >= FEWEST:
            return 0
        if real is not None and real >= FEWEST and imaginary is None:
            return 1 if workings.of(value, high)[0][0] > 0 else -1
    return None


def is_told_from_0(value):
    """Whether the workings `sign` makes, to as many digits, show FEWEST
    digits of the real part of `value` or of its imaginary part: it is
    then not 0, whether or not it is real."""
    counts, workings = [FEWEST + DIGITS], _Workings(None)
    while counts[-1] * 2 <= SIGN_MOST:
        counts.append(counts[-1] * 2)
    try:
        for low, high in zip(counts, counts[1:]):
            value, told = _shown(value, low, high, workings)
            if value.is_Rational:
                return value != 0
            if told is not None and any(found is not None and found >= FEWEST for found in told):
                return True
    except RecursionError:
        # As in `sign`: the request ends.
        raise
    except Exception:  # noqa: BLE001 - a number SymPy cannot work out in decimals shows nothing
        return False
    return False


def is_shown_not_zero(value):
    """Whether `value`, a number, is shown not to be 0: two workings of it,
    to FEWEST digits and DIGITS more and to twice that, show FEWEST digits
    of its real part or of its imaginary part by the rule above, whether
    or not the other part is known. The
    whole of it is not put to the proof that it is exactly 0: shown to be
    0 or shown nothing of, it is not shown not to be 0. Nothing is shown
    of one written past LARGEST, which is not worked out: the difference
    of an antiderivative's derivative and its integrand runs to thousands
    of operations, and its workings took five times as long as the
    integral."""
    workings, told, low = _Workings(None), None, FEWEST + DIGITS
    if size_written(value) > LARGEST:
        # One working of a difference this long takes as long as the
        # integral it is the check of.
        return False
    try:
        if not value.is_Rational:
            # The whole first: where its own two workings show no digit of
            # it, nothing its nodes show can show it not to be 0, and they
            # are not worked out. A difference that is 0 is long to work
            # out node by node: SymPy works each that cancels to more and
            # more digits.
            (before, lost), (after, gone) = workings.of(value, low), workings.of(value, 2 * low)
            if not lost and not gone and all(
                    one == 0 and other == 0 or _agreed(one, other) < 1 for one, other in zip(before, after)):
                return False
        while not value.is_Rational:
            workings.spared = value
            told = _pair(value, low, 2 * low, workings, True)
            if not isinstance(told, sympy.Basic):
                break
            # A node of it that is shown to be 0 is 0 in what holds it.
            value = value.xreplace({told: sympy.S.Zero})
    except RecursionError:
        # As in `sign`: the request ends.
        raise
    except Exception:  # noqa: BLE001 - a number SymPy cannot work out in decimals shows nothing
        return False
    if value.is_Rational:
        return value != 0
    return told is not None and any(found is not None and found >= FEWEST for found in told)


def _exactly(value, digits):
    """The decimal of a fraction that a number is shown to be: an exact 0,
    or the fraction's digits."""
    if value == 0:
        return sympy.S.Zero
    return _rounded(_float(value, digits + DIGITS), digits)


def _workings(value, digits):
    """The digits of each working in turn, as the docstring above says:
    two at the least."""
    near = [digits + more for more in NEAR_DIGITS]
    if value.has(*UNDONE):
        yield from near
        return
    nodes = _nodes(value)
    dear = sum(1 for node in nodes if _is_dear(node))
    weight = len(nodes) + DEAR * dear
    count = digits + DIGITS
    first = near if dear else [count]
    yield from first
    spent = weight * sum(one**2 for one in first)
    while count == digits + DIGITS or count * 2 <= MOST and spent + weight * (count * 2) ** 2 <= MOST_WORK:
        count *= 2
        spent += weight * count**2
        yield count


def _nodes(value):
    """The nodes of `value` that are worked out, each once, one after those
    it is made of and `value` last: every number in it that is made of other
    numbers, and whatever is not, which is worked out whole."""
    found = {}

    def walk(node):
        if node in found or node.is_Atom and node is not value:
            return
        if _is_made_of_numbers(node):
            for part in node.args:
                walk(part)
        found[node] = None
    walk(value)
    return list(found)


def _is_made_of_numbers(node):
    return bool(node.args) and all(isinstance(part, sympy.Expr) and part.is_number for part in node.args)


def _is_dear(node):
    """Whether a node costs much to work out: a function that is not in
    CHEAP, or what is worked out whole."""
    return _is_whole(node) or isinstance(node, sympy.Function) and not isinstance(node, CHEAP)


def _is_whole(node):
    """Whether a node is worked out whole, as an integral is and a root of
    a polynomial that SymPy has isolated: it is not a number alone and is
    not made of numbers."""
    return not node.is_Atom and not _is_made_of_numbers(node)


def _put(node, values):
    """`node` with each node in `values` as its value there, in the nodes
    that are made of numbers and not in what is worked out whole: a root
    of a polynomial that SymPy has isolated is of that polynomial and of no
    other."""
    if node in values:
        return values[node]
    if not values or not _is_made_of_numbers(node):
        return node
    parts = [_put(part, values) for part in node.args]
    return node if all(new is old for new, old in zip(parts, node.args)) else node.func(*parts)


class _Workings:
    """The workings of the nodes of one number: each node once to each
    count of digits. What is worked out whole stands as its working in the
    workings of what holds it, so an integral is worked out once to each
    count and not once for each node above it, and a sum worked out
    another way is that in each. Any other node is worked out from the
    number as it is written: where its terms cancel SymPy then works them
    out to more digits, as it cannot from a float. `another` is the count
    of the working in which an infinite sum or product is worked out
    another way than SymPy's (sums.py)."""

    def __init__(self, another):
        self.another = another
        self.found = {}
        self.whole = {}
        self.shown = {}
        self.nothing = set()
        # A number that is not put to the proof that it is exactly 0.
        self.spared = None

    def of(self, node, count):
        """The working of `node` to `count` digits: its real and imaginary
        parts and nothing, or two zeros and the key that says why it has no
        finite value."""
        if (node, count) not in self.found:
            whole = self.whole.setdefault(count, {})
            if count == self.another and isinstance(node, (sympy.Sum, sympy.Product)):
                working = _another(node, count)
            else:
                working = _working(node, count, whole)
            self.found[(node, count)] = working
            if not working[1] and _is_whole(node):
                whole[node] = working[0][0] + working[0][1] * sympy.I
        return self.found[(node, count)]

    def is_zero(self, value):
        """Whether `value` is shown to be exactly 0, tried once."""
        if value is self.spared:
            return False
        if value not in self.shown:
            self.shown[value] = _is_shown_zero(value)
        return self.shown[value]


def _pair(value, low, high, workings, is_either=False):
    """What two workings of `value`, to `low` digits and to `high`, show:
    for its real part and its imaginary part, the digits shown, or None for
    a part that is 0. None where a node of it is not shown, and a node
    itself where that node is shown to be exactly 0. Where `is_either`, one
    part of `value` itself may be as good as 0 and not shown to be."""
    told, alike = None, []
    for node in _nodes(value):
        (before, lost), (after, gone) = workings.of(node, low), workings.of(node, high)
        if lost or gone:
            return None
        told = [None if one == 0 and other == 0 else _agreed(one, other) for one, other in zip(before, after)]
        small = [abs(part) * sympy.Integer(10) ** (high // 2) <= 1 for part in after]
        if all(found is None or found < 1 for found in told):
            # No part of the node is shown: it is 0, or it is not known.
            if all(small) and workings.is_zero(node):
                return node
            return None
        for place, found in enumerate(told):
            if found is not None and found < 1:
                if not small[place] or not (is_either and node is value) and not _is_zero_part(node, place, workings):
                    return None
                told[place] = None
        if any(found is not None and _is_same(one, other) for found, one, other in zip(told, before, after)):
            alike.append(node)
    moved = {}
    for leaf in {part for node in _nodes(value) if _is_made_of_numbers(node) for part in node.args if part.is_Rational}:
        image = _float(leaf, high)
        if _is_same(_float(leaf, low), image) and sympy.Rational(image) != leaf:
            moved[leaf] = _nudged(image, low, 1 if leaf > sympy.Rational(image) else -1)
    if alike or moved:
        try:
            return _moved(value, low, high, workings, told, alike, moved)
        except (ArithmeticError, ValueError):
            # What was moved has no value where it is put.
            return None
    return told


def _moved(value, low, high, workings, told, alike, moved):
    """What `_pair` gives once each node that its two workings make the
    same number (`alike`), and each fraction they read as one float that it
    is not (`moved`, with what it is moved to), is moved by one in the last
    digit of the lower working, and every node that holds one is worked out
    a third time, to `low` digits, from what was moved. None where a third
    working does not agree with the second on some digits, or has a part
    that the two made 0: the workings could not see what that node turns
    on."""
    told = list(told)
    for node in _nodes(value):
        if node.is_Pow and _is_past(node, low, high, workings, moved):
            return None
        there = _put(node, moved)
        if there is node and node not in alike:
            continue
        after = workings.of(node, high)[0]
        third, lost = workings.of(node, low) if there is node else _working(there, low, workings.whole.get(low, {}))
        if lost:
            return None
        third, same = list(third), False
        for place in (0, 1):
            if (node, place) in workings.nothing or third[place] == 0 and after[place] == 0:
                continue
            if _is_same(third[place], after[place]):
                # Still the same number: it is the node itself that is moved.
                third[place], same = _nudged(after[place], low, 1), True
            found = _agreed(third[place], after[place])
            if found < 1:
                return None
            if node == value:
                told[place] = min(told[place], found)
        if same:
            moved[node] = third[0] + third[1] * sympy.I
    return told


def _is_past(power, low, high, workings, moved):
    """Whether a power that holds what was moved has an exponent of
    10^`low` or more. One in the last of `low` digits of its base then
    changes the whole of it, so a third working would agree with nothing,
    and mpmath takes seconds over a float to such a power."""
    base, exponent = power.args
    if _put(base, moved) is base and _put(exponent, moved) is exponent:
        return False
    real, imaginary = (exponent, 0) if exponent.is_Rational else workings.of(exponent, high)[0]
    size = abs(real + imaginary * sympy.I)
    return bool(size >= sympy.Integer(10) ** low)


def _working(value, digits, whole=None):
    """The real and the imaginary part of `value` worked out to `digits`,
    each a float or 0, and nothing; or two zeros and the key that says why
    the working has no finite value. Each node in `whole` stands in it as
    its value there."""
    try:
        found = worked(_put(value, whole) if whole else value, digits)
    except ZeroDivisionError:
        return (sympy.S.Zero, sympy.S.Zero), "not-defined"
    except ValueError:
        # As mpmath says that the gamma function is at a pole.
        return (sympy.S.Zero, sympy.S.Zero), "could-not-do-this"
    if found.has(sympy.zoo, sympy.nan):
        return (sympy.S.Zero, sympy.S.Zero), "not-defined"
    if found.has(sympy.oo, -sympy.oo):
        return (sympy.S.Zero, sympy.S.Zero), "not-finite"
    if found.free_symbols or not found.is_number:
        raise Failed("could-not-do-this")
    parts = found.as_real_imag()
    if not all(part == 0 or isinstance(part, sympy.Float) for part in parts):
        raise Failed("could-not-do-this")
    return parts, None


class Isolated(sympy.Function):
    """A root of a polynomial with real numbers for coefficients that has no
    writing: the one root that isolate.py shows to be near a number. It
    holds the parts of that number, as fractions, and then the coefficients,
    and is real where the number is, which isolate.py shows too."""

    @classmethod
    def eval(cls, *parts):
        return None

    def _eval_is_real(self):
        return self.args[1] == 0

    def _eval_evalf(self, prec):
        return worked(self, sympy.core.evalf.prec_to_dps(prec))


ISOLATED = (sympy.CRootOf, Isolated)


def worked(value, digits):
    """`value` as SymPy works it out to `digits`, with each root of a
    polynomial that is only isolated, by SymPy (CRootOf) or by isolate.py
    (`Isolated`), worked out by `_root`."""
    if value.has(*ISOLATED):
        value = value.replace(lambda part: isinstance(part, ISOLATED), lambda part: _root(part, digits + DIGITS))
    return sympy.N(value, digits)


@sympy.core.cache.cacheit
def _root(isolated, digits):
    """A root of a polynomial that is only isolated, to `digits`: by
    Newton's method from START digits of it, which tell it from the
    polynomial's other roots: SymPy's, or the number isolate.py found it
    near. It is kept, as SymPy asks for it again for each sign and size of
    a number with it in it. SymPy's own way, narrowing down where the
    root is, takes 8 seconds for 100 digits of a root of x⁵ − x + 1 that is
    not real. Where the steps do not settle within NEAR_START of where they
    began, it is SymPy's, and of a root that SymPy has not isolated the
    request could not be done."""
    if isinstance(isolated, Isolated):
        start = sympy.N(isolated.args[0] + sympy.I * isolated.args[1], digits)
        coefficients = isolated.args[2:]
    else:
        start = sympy.N(isolated, START)
        coefficients = isolated.poly.all_coeffs()
    point, step, steps = start, None, 3
    while 2 ** (steps - 3) * START < digits:
        steps += 1
    for _ in range(steps):
        step = sympy.N(_newton(coefficients, point, digits), digits)
        point = sympy.N(point - step, digits)
    settled = abs(step) <= abs(point) / sympy.Integer(10) ** (digits - DIGITS // 2) and abs(point - start) <= NEAR_START
    if not settled and isinstance(isolated, Isolated):
        raise Failed("could-not-do-this")
    return point if settled else sympy.N(isolated, digits)


def _newton(coefficients, point, digits):
    """What a polynomial is over its slope at a number, to `digits` of the number: it is worked out in parts, by one
    pass over the coefficients, to as many digits more as its terms cancel to."""
    def parts(value, count):
        return tuple(sympy.Float(part, count) for part in sympy.N(value, count).as_real_imag())

    def times(one, other):
        return one[0] * other[0] - one[1] * other[1], one[0] * other[1] + one[1] * other[0]

    more = DIGITS
    while True:
        count = digits + more
        at, value, slope, terms = parts(point, count), (sympy.Float(0, count),) * 2, (sympy.Float(0, count),) * 2, 0
        size = sympy.Float(abs(at[0]) + abs(at[1]), START)
        for coefficient in coefficients:
            real, imaginary = parts(coefficient, count)
            slope = tuple(map(sum, zip(times(slope, at), value)))
            whole = times(value, at)
            value, terms = (whole[0] + real, whole[1] + imaginary), terms * size + abs(real) + abs(imaginary)
        under = slope[0] ** 2 + slope[1] ** 2
        # What rounding leaves of the value is its terms' size less `count` digits: over the slope that is to be
        # past the digits of the number.
        if under == 0 or more > digits + MOST or terms ** 2 * sympy.Float(10, START) ** (-2 * more + DIGITS) <= size ** 2 * under:
            break
        more *= 2
    if under == 0:
        return sympy.nan
    over = times(value, (slope[0], -slope[1]))
    return over[0] / under + sympy.I * over[1] / under


def _agreed(before, after):
    """How many digits of a part are shown by two workings of it: those
    they agree on, less SPARE, and no more than SymPy says either holds."""
    if before == 0 or after == 0:
        return 0
    held = min(before._prec, after._prec) * 30103 // 100000 - SPARE
    gap = abs((before - after) / after)
    if gap == 0:
        return held
    # The digits before the first of `gap`, from its size in bits and then
    # exactly: a logarithm costs more than both workings of a sine.
    _, _, exponent, bits = gap._mpf_
    digits = -(exponent + bits) * 30103 // 100000
    if 0 <= digits <= held + SPARE:
        digits += 1 if gap * sympy.Integer(10) ** (digits + 1) <= 1 else 0
    return min(held, digits - SPARE)


def _rounded(part, digits):
    """The float of `digits` digits nearest `part`, rounded in decimal, so
    that the digits it is written with are those of `part` rounded once.
    `part` is a working to more digits than those, and is moved to where
    its digits are a whole number as a float, to its own digits: as a
    fraction, 10 to the power of 10⁸ has more digits than there is room
    for. A number too large or too small to write as a decimal is refused
    before it is rounded: one with more noughts after its digits than a
    reply has bytes (coding.MAXIMUM_BYTES), or more before them than a
    decimal is read with (coding.MAXIMUM_PLACES)."""
    _, _, exponent, bits = part._mpf_
    size = (exponent + bits) * 30103 // 100000
    if size > coding.MAXIMUM_BYTES or -size > coding.MAXIMUM_PLACES + digits + 1:
        # It could not be written, and to round it takes longer than a
        # person waits: e to the power e²⁰ was not rounded in 20 s, nor
        # was π over 10 to the power 1,999,000. One this side of that is
        # written as it was: e to the power 4,000,000, of 1,737,178
        # digits, in 3 s.
        raise Failed("too-large")
    # The place of its first digit, to within one, from its size in bits:
    # by 0.30103 a bit, or for a number past 2 to the power WRITTEN by the
    # logarithm of 2 to as many digits as tell its place.
    if abs(exponent) <= WRITTEN:
        places = digits - 1 - (exponent + bits - 1) * 30103 // 100000
    else:
        # The exponent's digits are counted from its text: it has 8 at the
        # most, as a number past what a decimal holds is refused above.
        a_bit = sympy.N(sympy.log(2) / sympy.log(10), DIGITS + len(str(abs(exponent))))
        places = digits - 1 - int(sympy.floor((exponent + bits - 1) * a_bit))
    ten = sympy.Float(10, part._prec * 30103 // 100000 + 1)
    while True:
        # By a whole power of 10 either way and not by 10 to a negative
        # power, which no float holds. A large power of 10 is rounded too,
        # in the last digits of the working, which are past those kept.
        moved = sympy.Rational(abs(part) * ten**places if places >= 0 else abs(part) / ten**-places)
        whole = sympy.Integer(sympy.floor(moved + sympy.Rational(1, 2)))
        if whole >= 10**digits:
            places -= 1
        elif whole < 10 ** (digits - 1):
            places += 1
        else:
            return _written(-whole if part < 0 else whole, places, digits)


def of_all_between(low, high, digits):
    """The decimal of `digits` significant digits, as a float, that every number
    from the fraction `low` to the fraction `high` is rounded to, a half away
    from 0; or None where there is no one such."""
    if low.p * high.p <= 0:
        return None
    # The place of its first digit, to within one, from its size in bits.
    size = (int(abs(low.p)).bit_length() - int(low.q).bit_length()) * 30103 // 100000
    places = digits - 1 - size
    while True:
        moved = [abs(end) * sympy.Integer(10) ** places + sympy.Rational(1, 2) for end in (low, high)]
        whole, other = (sympy.floor(end) for end in moved)
        if whole != other:
            return None
        if whole >= 10**digits:
            places -= 1
        elif whole < 10 ** (digits - 1):
            places += 1
        else:
            return _written(-whole if low < 0 else whole, places, digits)


def _written(whole, places, digits):
    """The float of `digits` digits nearest `whole` over 10 to the power
    `places`. It is read from its digits, as a decimal is, but for a power
    of 10 past WRITTEN: read so, 10 to the power 10³⁵ is first written out
    as a whole number, which does not end."""
    if abs(places) <= WRITTEN:
        return sympy.Float("%se%s" % (whole, -places), digits)
    power = sympy.Float(10, digits + DIGITS) ** abs(places)
    return sympy.Float(sympy.Float(whole, digits + DIGITS) / power if places > 0 else whole * power, digits)


def last_place(part):
    """One in the last digit of `part` as it is written, where `part` is
    a float as `_rounded` makes one; and 0 of 0."""
    if part == 0:
        return sympy.S.Zero
    digits = (2 * part._prec * 30103 + 100000) // 200000 - 1
    # A float is a little off the decimal it is written as: half of one in
    # its last digit more is on the same side of each power of 10 as that.
    size = abs(part) * (1 + sympy.Rational(5, 10 ** (digits + 1)))
    first = sympy.floor(sympy.log(size) / sympy.log(sympy.Float(10, 30)))
    # And a logarithm may be rounded to the wrong side of a whole number.
    first += 1 if size >= sympy.Integer(10) ** (first + 1) else -1 if size < sympy.Integer(10) ** first else 0
    return sympy.Integer(10) ** (first - digits + 1)


def _is_real(value):
    """Whether `value` is known to be real: SymPy says so, or does once
    each integral, sum and product left undone in it, over real limits and
    real wherever its variable is between them, stands as a real number."""
    if value.is_real:
        return True
    undone = value.atoms(*UNDONE)
    if not undone or not all(_real_between(template) for template in undone):
        return False
    return bool(value.subs({template: sympy.Dummy(real=True) for template in undone}).is_real)


def _real_between(template):
    """Whether an integral, a sum or a product is of what is real between
    limits that are real: its variable is a real number there, a whole one
    in a sum or a product, above 0 where its lower limit is not below 0 and
    below 0 where its upper limit is not above 0."""
    body = template.function
    for name, *ends in template.limits:
        if len(ends) != 2 or not all(end.is_extended_real for end in ends):
            return False
        sign = {"positive": True} if ends[0].is_nonnegative else {"negative": True} if ends[1].is_nonpositive else {}
        whole = {} if isinstance(template, sympy.Integral) else {"integer": True}
        body = body.subs(name, sympy.Dummy(real=True, **sign, **whole))
    return bool(body.is_real)


def _is_same(one, other):
    """Whether two floats, which may hold different numbers of digits, are
    the same number."""
    return one != 0 and other != 0 and one._mpf_ == other._mpf_


def _nudged(part, digits, toward):
    """`part`, a float, moved by one in the last of `digits` digits, up in
    size where `toward` is 1 and down where it is −1."""
    return part * (1 + sympy.Rational(toward, 10**digits))


def _another(template, digits):
    """The working of an infinite sum or product by sums.py, as `_working`
    gives one."""
    try:
        return sums.another(template, digits), None
    except (ArithmeticError, NotImplementedError, TypeError, ValueError):
        return (sympy.S.Zero, sympy.S.Zero), "could-not-do-this"


def _is_zero_part(node, place, workings):
    """Whether the real part of `node`, for `place` 0, or its imaginary
    part, for 1, is shown to be exactly 0: SymPy knows the node to be
    imaginary, or real, or the part is shown to be 0."""
    known = (node.is_imaginary, _is_real(node))[place]
    if not known:
        if size_written(node) > LARGEST or _spread(node) > MOST_TERMS:
            return False
        # As written, and with acosh and the like written as logarithms:
        # SymPy parts the logarithm of a negative number, and not acosh −9.
        if not any(workings.is_zero(form.as_real_imag()[place]) for form in (node, node.rewrite(sympy.log))):
            return False
    workings.nothing.add((node, place))
    return True


def _is_shown_zero(value):
    """Whether `value` is shown to be exactly 0, as the docstring above
    says, by steps each of which is bounded."""
    if value.has(*UNDONE) or size_written(value) > LARGEST or _spread(value) > MOST_TERMS:
        return False
    written = value.rewrite(sympy.exp)
    if written.count_ops() > LARGEST or _spread(written) > MOST_TERMS:
        return False
    written = _expanded(written)
    steps = (lambda: value, lambda: _expanded(value), lambda: written,
             lambda: _expanded(sympy.logcombine(written, force=True).doit()),
             lambda: _expanded(sympy.sqrtdenest(value)))
    return any(step() == 0 for step in steps)


def size_written(value):
    """No fewer than the operations of `value` once its functions are
    written as powers of e, counted and not written: a sine is written
    with what it is of twice over, and a tangent four times, so that one
    nested 12 deep is thousands of operations where it is typed with 12."""
    inside = sum(size_written(part) for part in value.args)
    return 1 + inside * (4 if isinstance(value, FOURFOLD) else 2 if isinstance(value, TWOFOLD) else 1)


def _expanded(value):
    """`value` expanded, but for its logarithms: to expand the logarithm
    of a whole number SymPy looks for what it is a power of, which is slow
    for one of thousands of digits."""
    return sympy.expand(value, log=False)


def _spread(value):
    """No fewer than the terms that expanding `value` makes, of it or of
    what is inside a function in it."""
    if value.is_Add:
        return sum(_spread(part) for part in value.args)
    if value.is_Mul:
        terms = 1
        for part in value.args:
            terms *= _spread(part)
            if terms > MOST_TERMS:
                break
        return terms
    if value.is_Pow and value.exp.is_Rational:
        terms, power = _spread(value.base), abs(int(value.exp))
        if terms == 1 or power < 2:
            return terms
        return MOST_TERMS + 1 if power > MOST_TERMS else int(sympy.binomial(power + terms - 1, terms - 1))
    return max([1] + [_spread(part) for part in value.args])
