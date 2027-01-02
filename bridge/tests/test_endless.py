"""Polynomial equations with no end of solutions, asked as the app asks them (bridge/endless.py)."""

import json
import unittest

import sympy
from sympy.polys.orderings import grevlex
from sympy.polys.rings import ring

import bridge
from bridge import endless
from bridge.sentences import Failed
from bridge.tests import patch
from bridge.tests.test_systems import eq, request, solved, text
from bridge.tests.test_together import CIRCLE, NO_END, XY, X, Y, Z, by, over, power, total

ENTRIES = [["a", "b"], ["c", "d"]]


def families(rows, unknowns="xy"):
    """Each family in short, with what is not to be 0 in it; or the sentence."""
    replied = json.loads(bridge.reply(request(rows, unknowns)))
    if "failed" in replied:
        return replied["failed"]
    (case,), found = replied["cases"], []
    form = case["forms"][0]["expression"]
    for one in form[1:] if form[0] == "list" else [form]:
        held = one[2:] if one[0] == "where" else []
        found.append(" | ".join([solved(one[1] if held else one), *("%s ≠ %s" % (text(left), text(right)) for _, left, right in held)]))
    return found


def times(one, other):
    return [[total(*('["mul",%s,%s]' % (_said(row[at]), _said(other[at][column])) for at in range(2))) for column in range(2)]
            for row in one]


def _said(entry):
    return '"%s"' % entry if entry in ("a", "b", "c", "d") else str(entry)


def same(one, other):
    return [eq(first, _said(second)) for left, right in zip(one, other) for first, second in zip(left, right)]


class EndlessTests(unittest.TestCase):
    def test_a_matrix_whose_square_is_the_identity(self):
        self.assertEqual(families(same(times(ENTRIES, ENTRIES), [[1, 0], [0, 1]]), "abcd"), [
            "-1, 0, 0, -1", "1, 0, 0, 1", "-1, t1, 0, 1", "1, t1, 0, -1", "(-1·t1), ((1 + (-1·(t1^2)))/t2), t2, t1 | t2 ≠ 0"])

    def test_other_equations_of_a_matrix(self):
        square = times(ENTRIES, ENTRIES)
        self.assertEqual(families(same(square, [[0, 0], [0, 0]]), "abcd"),
                         ["0, t1, 0, 0", "(-1·t1), ((-1·(t1^2))/t2), t2, t1 | t2 ≠ 0"])
        self.assertEqual(families(same(square, ENTRIES), "abcd"), [
            "0, 0, 0, 0", "1, 0, 0, 1", "0, t1, 0, 1", "1, t1, 0, 0",
            "(1 + (-1·t1)), ((t1 + (-1·(t1^2)))/t2), t2, t1 | t2 ≠ 0"])
        given = [[1, 2], [3, 4]]
        self.assertEqual(families(same(times(given, ENTRIES), times(ENTRIES, given)), "abcd"),
                         ["(t1 + (-1·t2)), ((2·t2)/3), t2, t1"])
        # I, the real ones with d + a = −1, and those with the other cube roots of 1.
        cube = families(same(times(square, ENTRIES), [[1, 0], [0, 1]]), "abcd")
        self.assertEqual(cube[:2], ["1, 0, 0, 1", "((-1·t1) + -1), (((-1·(t1^2)) + (-1·t1) + -1)/t2), t2, t1 | t2 ≠ 0"])
        self.assertEqual(len(cube), 12)

    def test_a_product_is_0_where_a_factor_is(self):
        self.assertEqual(families([eq(XY, 0)]), ["0, t1", "t1, 0"])
        self.assertEqual(families([eq(power(X, 2), power(Y, 2))]), ["(-1·t1), t1", "t1, t1"])
        self.assertEqual(families([eq(by(X, total(Y, -1)), 0), eq(power(X, 2), X)]), ["1, 1", "0, t1"])
        self.assertEqual(families([eq(XY, 0), eq(by(X, Z), 0)], "xyz"), ["t1, 0, 0", "0, t1, t2"])
        # What is a factor several times over is one.
        self.assertEqual(families([eq(power(XY, 2), 0), eq(by(power(X, 3), Y), 0)]), ["0, t1", "t1, 0"])

    def test_nothing_is_divided_by_that_may_be_0(self):
        self.assertEqual(families([eq(XY, 1)]), ["(1/t1), t1 | t1 ≠ 0"])
        self.assertEqual(families([eq(by(X, Z), power(Y, 2))], "xyz"), ["t1, 0, 0", "((t1^2)/t2), t1, t2 | t2 ≠ 0"])
        self.assertEqual(families([eq(by(X, total(Y, -1)), total(power(Y, 2), -1))]), ["t1, 1", "(t1 + 1), t1"])

    def test_what_is_typed_to_be_divided_by_is_not_0_in_a_family(self):
        self.assertEqual(families([eq(over(power(X, 2), X), Y)]), ["t1, t1 | t1 ≠ 0"])
        self.assertEqual(families([eq(total(over(1, X), over(1, Y)), over(1, 2))]), ["((2·t1)/(t1 + -2)), t1 | t1 ≠ 0 | t1 ≠ 2"])
        self.assertEqual(families([eq(over(XY, X), 0)]), ["t1, 0 | t1 ≠ 0"])
        self.assertEqual(families([eq(over(by(X, total(Y, -1)), total(power(X, 2), Y)), 0)]),
                         ["0, t1 | t1 ≠ 0", "t1, 1 | (t1^2) ≠ -1"])

    def test_the_real_solutions_in_a_family_with_i_in_it_are_given_before_it(self):
        self.assertEqual(families([eq(CIRCLE, 0)]), ["0, 0", "(-1·i·t1), t1", "(i·t1), t1"])
        # (x² + y)² + 2(y + 1)² = 0.
        both = total(power(X, 4), by(2, by(power(X, 2), Y)), by(3, power(Y, 2)), by(4, Y), 2)
        self.assertEqual(families([eq(both, 0)])[:2], ["-1, -1", "1, -1"])
        self.assertEqual(len(families([eq(both, 0)])), 4)
        # Once, where a family with no i in it has it too: y⁴ = 9x⁴.
        self.assertEqual(families([eq(power(Y, 4), by(9, power(X, 4)))]), [
            "((-1·sqrt(3)·t1)/3), t1", "((sqrt(3)·t1)/3), t1", "((-1·sqrt(3)·i·t1)/3), t1", "((sqrt(3)·i·t1)/3), t1"])
        # And none where none is.
        self.assertEqual(len(families([eq(power(total(X, Y), 2), -1)])), 2)

    def test_a_factor_may_have_the_root_of_a_number_in_it(self):
        self.assertEqual(families([eq(power(X, 2), by(2, power(Y, 2)))]), ["(-1·sqrt(2)·t1), t1", "(sqrt(2)·t1), t1"])
        # The same root is in two of them, with each sign.
        W = '"w"'
        self.assertEqual(len(families([eq(power(X, 2), by(2, power(Y, 2))), eq(power(Z, 2), by(2, power(W, 2)))], "xyzw")), 4)
        # One of 64 binary digits is let in, and one of more is not taken apart.
        for number in (2 ** 63 - 25, 2 ** 64 - 59):
            self.assertEqual(families([eq(power(X, 2), by(number, power(Y, 2)))]),
                             ["(-1·sqrt(%d)·t1), t1" % number, "(sqrt(%d)·t1), t1" % number])
        self.assertEqual(families([eq(power(X, 2), by(2 ** 80 + 13, power(Y, 2)))]), NO_END)

    def test_a_quotient_with_the_root_of_a_number_in_it_is_in_lowest_terms(self):
        less = total(Z, by(-1, X))
        for square, root in ((2, "sqrt(2)"), (-1, "i")):
            found = families([eq(power(X, 2), square), eq(by(Y, less), 1)], "xyz")
            self.assertEqual(len(found), 2)
            for one, sign in zip(found, ("", "-1·")):
                self.assertNotIn("^", one)
                self.assertTrue(one.startswith("(-1·%s), " % root if not sign else root + ", "), one)
                self.assertTrue(one.endswith("t1 ≠ %s" % (root if sign else "(-1·%s)" % root)), one)

    def test_what_is_given_is_written_with_the_least_numbers(self):
        # 6xy = 3 − 3y, and (y + x + 1/2)² + 4x² = 0, where nothing is divided by but a number.
        self.assertEqual(families([eq(by(6, XY), total(3, by(-3, Y)))]), ["((1 + (-1·t1))/(2·t1)), t1 | t1 ≠ 0"])
        both = total(power(total(X, Y, '["div",1,2]'), 2), by(4, power(X, 2)))
        for one in families([eq(both, 0)], "yx")[1:]:
            self.assertNotIn("/2), t1", one)

    def test_a_family_in_others_is_left_out(self):
        # (1 − 2t, t, 0, 0) is in the last but at t = 0, and there in the second.
        with_none = same(times(times(ENTRIES, [[1, 0], [2, 0]]), ENTRIES), ENTRIES)
        self.assertEqual(families(with_none, "abcd"), [
            "0, 0, 0, 0", "1, 0, t1, 0", "(1 + (-2·t1)), t1, ((t2 + (-2·t1·t2))/t1), t2 | t1 ≠ 0"])

    def test_what_was_taken_not_to_be_0_on_the_way_is_not_asked(self):
        # X·Xᵀ = 0: b is divided by on the way, and a = ib, c = id holds where it is 0 too.
        turned = [["a", "c"], ["b", "d"]]
        self.assertEqual(families(same(times(ENTRIES, turned), [[0, 0], [0, 0]]), "abcd"),
                         ["0, 0, 0, 0", "(-1·i·t1), t1, (-1·i·t2), t2", "(i·t1), t1, (i·t2), t2"])

    def test_what_lies_in_another_but_where_that_divides_by_0_is_to_be_in_a_third(self):
        only, x, y = ring("x y", sympy.ZZ, grevlex)
        worked = endless._Worked([x - y], [])
        _, x, y = worked.ring.gens
        line, over, nothing = (endless.Place(*those) for those in (([], [], {2: (x, only.one.set_ring(worked.ring))}),
                                                                  ([], [], {2: (x ** 2, x)}), ([x, y], [])))
        self.assertFalse(worked._lies_in(line, [over]))
        self.assertTrue(worked._lies_in(line, [over, nothing]))

    def test_a_solution_alone_that_is_not_real_is_left_out_where_a_family_has_it(self):
        # X·Xᵀ = 0 with a + d = 1: a = 1, b = −i, c = d = 0 is in the last, at t = 0.
        turned = [["a", "c"], ["b", "d"]]
        rows = [*same(times(ENTRIES, turned), [[0, 0], [0, 0]]), eq(total('"a"', '"d"'), 1)]
        self.assertEqual(families(rows, "abcd"), ["(1 + (-1·t1)), (i + (-1·i·t1)), (-1·i·t1), t1",
                                                  "(1 + (-1·t1)), ((i·t1) + (-1·i)), (i·t1), t1"])

    def test_what_divides_is_what_is_left_of_it_where_the_equations_hold(self):
        # (x² − z)² + 2(z(3y + 1) + 1)² = 0 has families with x⁴ = −2 where y is a number times z over z.
        first, second = total(power(X, 2), by(-1, Z)), total(by(Z, total(by(3, Y), 1)), 1)
        found = families([eq(total(power(first, 2), by(2, power(second, 2))), 0)], "xzy")
        those = [one for one in found if ", t1, " in one and "t1" not in one.split(", ")[0]]
        self.assertEqual((len(those), [one for one in those if "≠" in one]), (4, []))

    def test_what_the_rules_do_not_finish_is_not_given_in_part(self):
        self.assertEqual(families([eq(CIRCLE, 4), eq(by(2, CIRCLE), 8)]), NO_END)
        self.assertEqual(families([eq(by(X, total(CIRCLE, -4)), 0)]), NO_END)
        with patch.attribute(endless, "MOST_STATES", 2):
            self.assertEqual(families([eq(XY, 0)]), NO_END)

    def test_no_more_families_are_given_than_the_most(self):
        def factors(name, count):
            return [total('"%s"' % name, -number) for number in range(1, count + 1)]

        def product(*those):
            return eq('["mul",%s]' % ",".join(those), 0)
        rows = [product(*factors("x", 2), *factors("y", 2)), product(*factors("z", 3), *factors("w", 3))]
        self.assertEqual(len(families(rows, "xyzw")), 24)
        rows[0] = product(*factors("x", 2), *factors("y", 3))
        self.assertEqual(families(rows, "xyzw"), NO_END)
        # As they are written: the roots of one polynomial are so many.
        with patch.attribute(endless, "MOST_FAMILIES", 4):
            self.assertEqual(families([eq(by(Y, total(power(X, 4), X, 1)), 0)]), NO_END)

    def test_what_would_take_long_to_take_into_factors_is_not_begun(self):
        for count in (45, 60, 100):
            x, y = ring("x y", sympy.ZZ, grevlex)[1:]
            with self.assertRaises(Failed):
                endless._Worked([x - y], [])._factors(x ** count - y ** count)
            self.assertEqual(families([eq(power(X, count), power(Y, count))]), NO_END)
        self.assertEqual(families([eq(power(total(power(X, 2), by(-1, power(Y, 2))), 20), power(Z, 20))], "xyz"), NO_END)

    def test_a_family_that_does_not_solve_is_not_given(self):
        put = endless.Place.giving
        with patch.attribute(endless.Place, "giving", lambda self, place, over, under: put(self, place, -over, under)):
            self.assertEqual(families([eq(XY, 1)]), "check-failed")
        with patch.attribute(endless._Worked, "finished", lambda self, place: []):
            self.assertEqual(families([eq(XY, 1)]), "check-failed")

    def test_factors_are_multiplied_out_again(self):
        _, x, y = ring("x y", sympy.ZZ, grevlex)
        worked = endless._Worked([x - y], [])
        self.assertEqual(worked._factors(-2 * x ** 2 * y), [y, x])
        with patch.attribute(worked, "_taken_apart", lambda one: (1, [(x, 1)])), self.assertRaises(Failed):
            worked._factors(-2 * x ** 2 * y)


if __name__ == "__main__":
    unittest.main()
