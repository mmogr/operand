"""The members of a family are held to the equation as typed: those it has
no value at are found exactly, for every whole number, and the rest are
shown to solve it at whole numbers small, negative and large."""

import json
import unittest

import sympy

from bridge import build, coding, members
from bridge.sentences import Failed

x = sympy.Symbol("x")
pi = sympy.pi


def typed(left, right="0"):
    """The equation the two structures spell, built with nothing worked out."""
    return build.as_typed(coding.structure(json.loads('["eq",%s,%s]' % (left, right))))


def lost(equation, offset, step):
    return members.lost(members.without_a_value(equation, x), x, sympy.Integer(0) + offset, step)


SIN = '["sin","x"]'


class MembersTests(unittest.TestCase):
    def test_the_parts_with_no_value_are_negative_powers_logarithms_and_the_functions_with_poles(self):
        for left, gaps in (
                (SIN, []), ('["div",%s,"x"]' % SIN, [x]), ('["tan","x"]', [sympy.cos(x)]),
                ('["mul",["cot","x"],["sec",["mul",2,"x"]]]', [sympy.sin(x), sympy.cos(2 * x)]),
                ('["csc","x"]', [sympy.sin(x)]), ('["ln",["add",["pow","x",2],1]]', [x**2 + 1]),
                ('["pow",["sin","x"],-2]', [sympy.sin(x)]), ('["pow",2,"x"]', []), ('["pow","x",2]', []),
                ('["asin","x"]', []), ('["ln",["tanh","x"]]', [sympy.tanh(x)])):
            with self.subTest(left):
                self.assertEqual(sorted(map(sympy.simplify, members.without_a_value(typed(left), x)), key=str),
                                 sorted(gaps, key=str))
        for left in ('["gamma","x"]', '["div",1,0]', '["integral",["div",1,"t"],"t",1,"x"]'):
            with self.subTest(left), self.assertRaises(Failed):
                members.without_a_value(typed(left), x)

    def test_a_single_member_with_no_value_is_found_however_far_out(self):
        self.assertEqual(lost(typed('["div",%s,"x"]' % SIN), 0, pi), (1, set(), {0}))
        far = typed('["div",%s,["add","x",["mul",-1000,["constant","pi"]]]]' % SIN)
        self.assertEqual(lost(far, 0, pi), (1, set(), {1000}))
        self.assertEqual(lost(far, 0, 2 * pi), (1, set(), {500}))
        # 1000π is no member of π/2 + kπ, nor 1 of kπ.
        self.assertEqual(lost(far, pi / 2, pi), (1, set(), set()))
        self.assertEqual(lost(typed('["div",%s,["add","x",-1]]' % SIN), 0, pi), (1, set(), set()))
        two = typed('["div",%s,["mul","x",["add","x",["mul",-1,["constant","pi"]]]]]' % SIN)
        self.assertEqual(lost(two, 0, pi), (1, set(), {0, 1}))
        self.assertEqual(lost(typed('["div",%s,["add",["pow","x",2],1]]' % SIN), 0, pi), (1, set(), set()))

    def test_whole_classes_of_members_with_no_value_are_found_from_one_of_each(self):
        # The classes are those of k over a whole turn of what is under each
        # function: two for a step of π, four for one of π/2.
        tangent = typed('["mul",["tan","x"],["cos","x"]]')
        self.assertEqual(lost(tangent, 0, pi), (2, set(), set()))
        self.assertEqual(lost(tangent, pi / 2, pi), (2, {0, 1}, set()))
        self.assertEqual(lost(tangent, 0, pi / 2), (4, {1, 3}, set()))
        self.assertEqual(lost(tangent, 0, pi / 4), (8, {2, 6}, set()))
        self.assertEqual(lost(tangent, 0, 2 * pi), (1, set(), set()))
        under = typed('["div",%s,["add",%s,["div",-1,2]]]' % (SIN, SIN))
        self.assertEqual(lost(under, 0, pi), (2, set(), set()))
        self.assertEqual(lost(under, pi / 6, 2 * pi), (1, {0}, set()))
        self.assertEqual(lost(under, pi / 6, 2 * pi / 3), (3, {0, 1}, set()))
        # In degrees a turn is 360.
        degrees = typed('["tan",["degrees","x"]]')
        self.assertEqual(lost(degrees, 0, sympy.Integer(90)), (4, {1, 3}, set()))
        # A single member of a class that is lost whole is not counted twice.
        both = typed('["div",["tan","x"],["add","x",["mul",-1,["div",["constant","pi"],2]]]]')
        self.assertEqual(lost(both, 0, pi / 2), (4, {1, 3}, set()))
        # Two functions, each with its own classes.
        two = typed('["mul",["tan","x"],["sec",["mul",3,"x"]]]')
        self.assertEqual(lost(two, 0, pi / 6), (12, {1, 3, 5, 7, 9, 11}, set()))

    def test_what_cannot_be_settled_exactly_is_not_guessed(self):
        for left, offset, step in (
                # The step moves what is under the sine by no rational multiple of π.
                ('["div",%s,["sin",["mul",["sqrt",2],"x"]]]' % SIN, 0, pi),
                # A part that is neither a polynomial nor only waves.
                ('["div",%s,["add","x",%s]]' % (SIN, SIN), 0, pi),
                ('["div",%s,["sin",["pow","x",2]]]' % SIN, 0, pi),
                # More classes than a family is given as.
                ('["div",%s,["cos",["div","x",360]]]' % SIN, 0, pi)):
            with self.subTest(left), self.assertRaises(Failed):
                lost(typed(left), offset, step)

    def test_a_number_is_whole_only_when_it_is_shown_to_be(self):
        self.assertEqual(members.whole(1000 * pi / pi), 1000)
        self.assertEqual(members.whole(sympy.Rational(-6, 2)), -3)
        self.assertIsNone(members.whole(1 / pi))
        self.assertIsNone(members.whole(sympy.Rational(1, 2)))
        self.assertIsNone(members.whole(sympy.Integer(10)**20 + sympy.Rational(1, 10**20)))
        self.assertEqual(members.whole(sympy.sin(pi / 6) * 2), 1)
        with self.assertRaises(Failed):
            # Within 10⁻²⁵ of 3, which SymPy cannot show it is or is not.
            members.whole(3 + sympy.exp(-200) * sympy.sin(1))

    def test_a_member_solves_the_equation_when_the_difference_falls_with_the_digits_worked_to(self):
        sine = typed(SIN)
        for k in members.TRIED:
            with self.subTest(k):
                self.assertTrue(members.solves(sine, x, k * pi))
                self.assertFalse(members.solves(sine, x, k * pi + sympy.Rational(1, 10**30)))
        self.assertTrue(members.all_solve(typed(SIN, '["div",1,2]'), x, pi / 6, 2 * pi))
        self.assertFalse(members.all_solve(typed(SIN, '["div",1,2]'), x, pi / 6, pi))
        self.assertTrue(members.all_solve(typed('["mul",["pow",["constant","e"],"x"],%s]' % SIN), x, 0, pi))
        self.assertTrue(members.all_solve(typed('["sin",["degrees","x"]]', '["div",1,2]'), x, 30, sympy.Integer(360)))
        # False at one class of k in nine, and that one no number of TRIED.
        self.assertNotIn(4, {k % 9 for k in members.TRIED})
        sines = ",".join('["sin",["add","x",["mul",%d,["div",["constant","pi"],9]]]]' % -j for j in range(9) if j != 4)
        product = typed('["mul",%s]' % sines)
        self.assertTrue(all(members.solves(product, x, k * pi / 9) for k in members.TRIED))
        self.assertFalse(members.solves(product, x, 4 * pi / 9))
        self.assertFalse(members.all_solve(product, x, 0, pi / 9))
        self.assertEqual(members.classes(product.atoms(sympy.sin), x, pi / 9), 18)
        self.assertEqual(members.classes(product.atoms(sympy.sin), x, pi), 2)
        self.assertIsNone(members.classes(product.atoms(sympy.sin), x, sympy.Integer(1)))
        # More classes than a family is tried at one of each of.
        slow = typed('["mul",%s,["sin",["div","x",1000]]]' % SIN)
        self.assertEqual(members.classes(slow.atoms(sympy.sin), x, pi), 2000)
        self.assertFalse(members.all_solve(slow, x, 0, pi))
        self.assertTrue(members.all_solve(slow, x, 0, 1000 * pi))
        # No value at k = 0, which is tried unless it is left out.
        quotient = typed('["div",%s,"x"]' % SIN)
        self.assertFalse(members.solves(quotient, x, sympy.Integer(0)))
        self.assertFalse(members.all_solve(quotient, x, 0, pi))
        self.assertTrue(members.all_solve(quotient, x, 0, pi, but=(0,)))


if __name__ == "__main__":
    unittest.main()
