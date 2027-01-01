"""Solve of an equation that divides by something with another name in it: that each
reply lists every root, and says so where one is none at some values of the names."""

import json
import unittest

import sympy

from bridge import build, coding, parameters, searches
from bridge.tests import patch, replies
from bridge.tests.test_coding import request
from bridge.tests.test_polynomials import built, refused

x, a, b = sympy.symbols("x a b")
REMARK = ["not-where-it-divides-by-zero"]
PI = ["constant", "pi"]
UNIT = ["constant", "i"]
LN2 = ["ln", 2]
# ln 4 − 2 ln 2, which is 0.
HIDDEN = ["add", ["ln", 4], ["mul", -2, LN2]]
# What each name is, together with every other: 0, two that differ in sign alone,
# and two that are not real among them.
VALUES = [sympy.Integer(0), sympy.Integer(1), sympy.Integer(-1), sympy.Integer(2), sympy.Rational(-7, 3),
          sympy.I, 1 - 2 * sympy.I]
# Those of them that are real, as a name is where something is asked of it.
REAL_VALUES = VALUES[:5]


def over(above, below):
    return ["div", above, below]


def add(*terms):
    return ["add"] + list(terms)


def less(one, other):
    return add(one, ["mul", -1, other])


def times(*parts):
    return ["mul"] + list(parts)


def power(base, exponent):
    return ["pow", base, exponent]


def typed(structure):
    return build.as_typed(coding.request(request(json.dumps(structure, separators=(",", ":"))))[1])


def asked(left, right=0, variable="x"):
    return json.loads(replies.reply(request(
        json.dumps(["eq", left, right], separators=(",", ":")), "solve", '"%s"' % variable)))


def abs_of(polynomial):
    """A polynomial or −1 times it, the one whose first term is above 0."""
    return polynomial.as_expr() * sympy.sign(polynomial.LC())


def listed(reply):
    found = reply["forms"][0]["expression"]
    return [value for _, _, value in (found[1:] if found[0] == "list" else [found])]


def is_met(statement, at):
    """Whether a statement of a condition holds at numbers for its names, by the decimals its sides come to:
    not where one has no value, or, but for "not equal", is not real."""
    relation, left, right = statement
    if left[0] in ("lt", "le"):
        return is_met(left, at) and is_met([relation, left[2], right], at)
    sides = typed(["eq", left, right])
    left, right = (sympy.N(side.xreplace(at).doit(), 40, chop=True) for side in (sides.lhs, sides.rhs))
    if left.has(sympy.zoo, sympy.nan) or right.has(sympy.zoo, sympy.nan):
        return False
    apart = left - right
    if relation == "ne":
        return bool(abs(apart) > 1e-25)
    if abs(apart) <= 1e-25:
        return relation in ("le", "ge")
    return apart.is_real is True and (apart > 0) == (relation in ("gt", "ge"))


# The lens formula and the like: each side, the variable, the count of roots and
# whether there is something to say of the names.
LENS = (over(1, "f"), add(over(1, "u"), over(1, "v")))
EQUATIONS = (
    (over("a", "x"), 3, "x", 1, True), (over(1, "x"), "a", "x", 1, False),
    (add(over(1, "x"), "x"), "a", "x", 2, False), (over(less(power("x", 2), "a"), less("x", 1)), 0, "x", 2, True),
    ("R", over("V", "I"), "I", 1, True), (over("V", "I"), "R", "I", 1, True), ("R", over("V", "I"), "V", 1, True),
    LENS + ("f", 1, True), LENS + ("u", 1, True), LENS + ("v", 1, True),
    (over("x", "a"), 3, "x", 1, True), (over("x", "a"), "b", "x", 1, True), (times("a", "x"), 3, "x", 1, False),
    (over("a", power("x", 2)), "b", "x", 2, True), (over(1, power("x", 2)), "a", "x", 2, False),
    (over("a", power(add("x", "b"), 3)), "c", "x", 3, True), (over("P", power(add(1, "r"), 5)), 2, "r", 5, True),
    (over(1, over(1, "x")), "a", "x", 1, True), (over("a", over("b", "x")), 2, "x", 1, True),
    (over(times(less("x", "a"), less("x", "b")), less("x", "a")), 0, "x", 1, True),
    (over(less("x", "a"), less("x", "b")), 2, "x", 1, True), (add(over("a", "x"), power("x", 2)), 1, "x", 3, True),
    (over(less(power("x", 2), 2), times("x", less("x", "a"))), 0, "x", 2, True),
    (over("c", power(less("x", 1), 10)), "a", "x", 10, True),
    # Each root divides by all that the equation does, as it is written, or one does not.
    ("S", over(times("a", less(1, power("r", 3))), less(1, "r")), "S", 1, False),
    ("S", over(times("a", less(1, power("r", 3))), less(1, "r")), "a", 1, False),
    (over("b", times("a", "x")), "c", "x", 1, True), (over(1, times("a", "x")), "b", "x", 1, False),
    # What is divided by is 2 at the root that divides by a, and 1 at the other.
    (over(times(less("x", 3), less(times("a", less("x", 3)), 1)), add(times("a", less("x", 3)), 1)), 0, "x", 2, False),
    # Not a quotient of polynomials in the names.
    (over(less("x", ["sqrt", "b"]), "a"), 0, "x", 1, True),
    # 1/(1 + a/b), which is written b/(a + b).
    ("K", over(1, add(1, over("a", "b"))), "K", 1, True),
    # Divided by in an exponent.
    (power("x", over("a", "a")), 2, "x", 1, True), (power("x", over("a", "a")), "b", "x", 1, True),
    ("x", power(2, over("a", "a")), "x", 1, True),
    (power(less("x", "a"), over("x", "x")), times(3, less("x", -2)), "x", 1, True),
    # Numbers that are not free of each other: one root is i or 2 ln 2, whatever a is,
    # and the other 1/a times one.
    (add("x", over(1, times("a", "x"))), times(UNIT, less(over(1, "a"), 1)), "x", 2, True),
    (less(less("x", times(UNIT, add(1, over(1, "a")))), over(1, times("a", "x"))), 0, "x", 2, True),
    (over(add(times("a", power("x", 2)), times(-1, add(times(2, LN2, "a"), 1), "x"), ["ln", 4]), times("a", "x")), 0,
     "x", 2, True),
    (add(power("x", 2), times(-1, ["ln", 4], "x"), times(-1, over("x", "a")), over(times(2, LN2), "a")), 0,
     "x", 2, True),
    (add(power("x", 2), over(1, "a")), times(UNIT, "x", less(over(1, "a"), 1)), "x", 2, True),
    # Nothing with a name in it is divided by.
    (over("x", 2), "a", "x", 1, False),
)


class ReplyTests(unittest.TestCase):
    def test_every_root_is_given_and_each_that_is_none_at_some_values_is_said_to_be(self):
        for left, right, variable, count, is_said in EQUATIONS:
            with self.subTest(left=left, right=right, variable=variable):
                with patch.routes_alone():
                    reply = asked(left, right, variable)
                self.assertNotIn("failed", reply)
                found = [built(value) for value in listed(reply)]
                # Of a polynomial the statements are said in place of the remark, whatever finds its roots, and of a
                # quotient beside it.
                is_all_said = "only-where" in reply and all(
                    side.is_polynomial(sympy.Symbol(variable)) for side in typed(["eq", left, right]).args)
                self.assertEqual((len(found), reply.get("remarks")), (count, REMARK if is_said and not is_all_said else None))
                self.assertEqual(reply["checked"], "symbolically")
                self.holds(typed(["eq", left, right]), sympy.Symbol(variable), found, is_said)

    def holds(self, equation, variable, found, is_said):
        """Puts each root back at every value of the other names in VALUES: that it
        solves the equation as typed or, only where that is said, divides by 0."""
        others = sorted(equation.free_symbols - {variable}, key=str)
        difference = equation.lhs - equation.rhs
        divisors = [part.base for side in equation.args for part in side.atoms(sympy.Pow) if part.exp.is_negative]
        is_seen = False
        for number in range(60):
            # Every value of the first name with every one of the second.
            at = {name: VALUES[number // len(VALUES) ** place % len(VALUES)] for place, name in enumerate(others)}
            for root in found:
                value = root.xreplace(at)
                if value.has(sympy.zoo, sympy.nan):
                    continue
                under = [self.number(part.subs(at).subs(variable, value)) for part in divisors]
                if any(part is None or abs(part) < 1e-25 for part in under):
                    is_seen = True
                    continue
                self.assertLess(abs(self.number(difference.subs(at).subs(variable, value))), 1e-25, (root, at))
        if not is_said:
            self.assertFalse(is_seen)

    def test_what_is_asked_of_the_names_holds_exactly_where_the_roots_solve_the_equation(self):
        for left, right, variable, _, is_said in EQUATIONS:
            with self.subTest(left=left, right=right, variable=variable):
                reply = asked(left, right, variable)
                said, equation = reply.get("only-where", []), typed(["eq", left, right])
                # The remark stays where solve's own method has not the same roots, or they ask nothing.
                self.assertTrue(said or not is_said or reply.get("remarks") in (REMARK, None))
                if any(isinstance(one, str) for one in said):
                    continue
                others = sorted(equation.free_symbols - {sympy.Symbol(variable)}, key=str)
                for number in range(60):
                    at = {name: REAL_VALUES[number // len(REAL_VALUES) ** place % len(REAL_VALUES)]
                          for place, name in enumerate(others)}
                    solve = [self.solves(equation, sympy.Symbol(variable), built(value).xreplace(at), at)
                             for value in listed(reply)]
                    if None not in solve and reply.get("remarks") != REMARK:
                        self.assertEqual(all(solve), all(is_met(one, at) for one in said), (at, said))

    def solves(self, equation, variable, root, at):
        """Whether a root solves an equation at numbers for its names, or None where the root has no value."""
        if root.has(sympy.zoo, sympy.nan):
            return None
        divisors = [part.base for side in equation.args for part in side.atoms(sympy.Pow) if part.exp.is_negative]
        under = [self.number(part.subs(at).subs(variable, root)) for part in divisors]
        if any(part is None or abs(part) < 1e-25 for part in under):
            return False
        return abs(self.number((equation.lhs - equation.rhs).subs(at).subs(variable, root))) < 1e-25

    @staticmethod
    def number(value):
        found = sympy.N(value, 40)
        return None if found.has(sympy.zoo, sympy.nan) else found

    def test_the_roots_are_written_as_a_book_writes_them(self):
        for left, right, variable, expected in (
                (over("a", "x"), 3, "x", [over("a", 3)]), (over(1, "x"), "a", "x", [over(1, "a")]),
                (over("V", "I"), "R", "I", [over("V", "R")]),
                LENS + ("f", [over(times("u", "v"), add("u", "v"))]),
                LENS + ("u", [over(times("f", "v"), add(times(-1, "f"), "v"))]),
                (over("F", times(PI, power("r", 2))), 1, "r", None)):
            with self.subTest(left=left, variable=variable):
                values = listed(asked(left, right, variable))
                if expected is not None:
                    self.assertEqual(values, expected)
                else:
                    self.assertEqual({sympy.simplify(built(value) ** 2) for value in values},
                                     {sympy.Symbol("F") / sympy.pi})

    def test_an_answer_given_before_is_given_with_the_same_roots(self):
        reply = asked("R", over("V", "I"), "V")
        self.assertEqual((listed(reply), reply["only-where"]), ([times("I", "R")], [["ne", "I", 0]]))
        self.assertNotIn("remarks", reply)
        self.assertEqual(set(asked(times("a", "x"), 3)), {"version", "forms", "checked", "only-where"})

    def test_roots_with_no_other_name_beside_one_that_cancels_are_found_as_any_are(self):
        # 1/x + x⁴ + a − a = 3 has five roots with no exact form.
        reply = asked(add(over(1, "x"), power("x", 4), "a", ["mul", -1, "a"]), 3)
        self.assertEqual((len(listed(reply)), reply["forms"][0]["approximate"], reply.get("remarks")), (5, True, None))
        self.assertEqual(asked(add("x", over("a", "a")), 3)["only-where"], [["ne", "a", 0]])

    def test_roots_of_the_first_and_second_degree_are_given_though_they_are_long(self):
        for left, right, variable, count in (
                (over(1, "f"), times(less("n", 1), add(over(1, "r"), times(-1, over(1, "s")),
                                                       over(times(less("n", 1), "d"), times("n", "r", "s")))), "n", 2),
                (over(add(times("a", "x"), "b"), add(times("c", "x"), "d")),
                 over(add(times("f", "x"), "g"), add(times("h", "x"), "k")), "x", 2),
                (over(less("x", 1), add("x", "a")), times(2, power(less("b", "a"), 3), less("c", 1)), "x", 1)):
            with self.subTest(left):
                with patch.routes_alone():
                    reply = asked(left, right, variable)
                self.assertEqual((len(listed(reply)), reply["remarks"]), (count, REMARK))
                self.holds(typed(["eq", left, right]), sympy.Symbol(variable),
                           [built(value) for value in listed(reply)], True)

    def test_what_is_not_shown_is_refused(self):
        for left, right in (
                # Of the fifth degree in x, and of the third with roots too long to write.
                (add(over("a", "x"), power("x", 4)), 1),
                (add(over("a", less("x", "b")), over("b", less("x", "a")), power("x", 2)), "c"),
                # Of the first, and too long.
                (over(power(add("a", "b", "c"), 6), "x"), power(add("a", "d"), 6)),
                # By 0, though it is not written as 0.
                (over(less("x", "a"), times("x", HIDDEN)), 0)):
            with self.subTest(left), patch.routes_alone():
                self.assertEqual(asked(left, right).get("failed"), "cannot-solve")
        # What no route shows, solve's own method does (stands.py): x − a is divided by itself, which is
        # never 0, and 1/x is the square root of another name.
        self.assertEqual(asked(over(less("x", "a"), add("x", times(-1, "a"), HIDDEN)), 0).get("failed"), "no-solution")
        self.assertEqual(listed(asked(over(1, "x"), ["sqrt", "a"])), [over(1, ["sqrt", "a"])])

    def test_a_list_shorter_than_the_degree_is_refused(self):
        equation = times(less("x", "a"), less(power("x", 2), "b"))
        self.assertEqual(len(listed(asked(over(equation, "x")))), 3)
        with patch.attribute(sympy, "solveset", lambda *_: sympy.FiniteSet(sympy.sqrt(b))), patch.routes_alone():
            self.assertEqual(asked(over(equation, "x")).get("failed"), "cannot-solve")

    def test_no_root_whatever_the_names_are(self):
        self.assertEqual(asked(over("a", times("a", "x"))).get("failed"), "no-solution")
        self.assertEqual(asked(over(less("x", "a"), power(less("x", "a"), 2))).get("failed"), "no-solution")

    def test_the_real_solutions_only_is_said_where_both_could_be(self):
        # (x + 1)¹⁵ = √2·a/a, whose real root alone is given.
        reply = asked(power(add("x", 1), 15), over(times(["sqrt", 2], "a"), "a"))
        self.assertEqual(reply["remarks"], ["real-solutions-only"])

    def test_the_other_form_of_such_roots_has_their_decimals(self):
        reply = asked(over(times(less(power("x", 2), 2), less("x", "a")), "x"))
        first = reply["forms"][0]["expression"]
        again = json.loads(replies.reply(
            ('{"version":6,"forms":%s}' % json.dumps(first, separators=(",", ":"))).encode("utf-8")))
        self.assertEqual([form["approximate"] for form in again["forms"]], [False, True])


class ReadTests(unittest.TestCase):
    def read(self, left, right=0):
        equation = typed(["eq", left, right])
        with sympy.evaluate(False):
            difference = sympy.Add(equation.lhs, sympy.Mul(-1, equation.rhs))
        # Nothing here is simplified or searched for.
        with patch.attribute(sympy, "simplify", refused), patch.attribute(searches, "SYMPYS", refused):
            return parameters.read(difference, x)

    def test_the_polynomials_and_what_is_0_where_a_root_may_be_none(self):
        square = power("x", 2)
        # None for nothing to read, and otherwise the factors and the conditions.
        for left, right, expected in (
                (over("a", "x"), 3, ([3 * x - a], [{a}])), (over(1, "x"), "a", ([a * x - 1], [set()])),
                (add(over(1, "x"), "x"), "a", ([x**2 - a * x + 1], [set()])),
                # Of what is divided by, a factor of the upper polynomial is left out.
                (over(less(square, power("a", 2)), less("x", "a")), 0, ([x + a], [{a}])),
                (over(over("x", "x"), "a"), 0, ([], [])),
                # 0 at a = 0, where every x is a root, and nowhere else.
                # No number solves it where a is not 0, and it has no value at 0.
                (over("a", "x"), 0, ([], [])),
                (over(1, times("a", "x")), "b", ([a * b * x - 1], [{a}])),
                # π is a letter, and ln 4 − 2 ln 2 is not shown to be other than 0.
                (over("a", "x"), PI, ([sympy.pi * x - a], [{a}])),
                (over(less("x", "a"), add("x", times(-1, "a"), HIDDEN)), 0, (None, None)),
                # Nor a·ln 4 to be other than 2a·ln 2, so that one root may be there twice.
                (over(times(less("x", times("a", ["ln", 4])), less("x", times(2, "a", ["ln", 2]))), "x"), 0,
                 (None, None)),
                # Nothing with a name in it is divided by.
                (times("a", "x"), 3, None), (over("x", 3), "a", None), (over(1, "x"), 3, None),
                # Not a quotient of polynomials, and too long to work out.
                (over(["sqrt", "x"], "a"), 1, (None, None)), (over(power("a", 40), "x"), 1, (None, None)),
                (over(power(add("a", "b", "c", "d", "x"), 20), "x"), 1, (None, None)),
                (times("x", power("a", times(-1, "n"))), 3, (None, None))):
            with self.subTest(left=left, right=right):
                found = self.read(left, right)
                if expected is None:
                    self.assertIsNone(found)
                    continue
                self.assertEqual(found.conditions and [{abs_of(part) for part in one} for one in found.conditions],
                                 expected[1])
                self.assertEqual(found.factors is None, expected[0] is None)
                for one, other in zip(found.factors or [], expected[0] or [], strict=True):
                    self.assertIn(sympy.expand(one - other), (0, sympy.expand(-2 * other)))

    def test_a_root_that_divides_by_all_of_it_is_never_one_that_is_none(self):
        found = self.read(over(1, times("a", "x")), "b")
        for root, may_be in ((1 / (a * b), False), (b / a, False), (sympy.sqrt(b / a), False), (1 / sympy.sqrt(a), False),
                             (1 / b, True), (a / b, True), (1 / (1 + a), True), (1 / (1 + sympy.sqrt(a)), True),
                             (1 / (b + 1 / a), True)):
            with self.subTest(root):
                self.assertEqual(found.may_be_none([root]), may_be)
                self.assertEqual(found.may_be_none([1 / a, root]), may_be)


if __name__ == "__main__":
    unittest.main()
