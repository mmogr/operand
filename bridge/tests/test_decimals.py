"""A decimal has no digit in it that is not right: it is given to the digits
two workings agree on, and a number not told from 0 is an exact 0 where it
is shown to be, and otherwise has no decimal."""

import sys
import unittest

import bridge
import sympy

from bridge import coding, decimals, points, signs
from bridge.sentences import Failed
from bridge.tests import patch, probe_decimals
from bridge.tests.test_coding import request
from bridge.tests.test_forms import forms

x, n = sympy.Symbol("x"), sympy.Symbol("n")
I = '["constant","i"]'
# cosh 400.5 − sinh 400.5 and cosh 4005 − sinh 4005, sin² 1.3 + cos² 1.3 − 1,
# and ln(1 + 10⁻⁵⁰).
SMALL = '["add",["cosh",["decimal",4005,1]],["mul",-1,["sinh",["decimal",4005,1]]]]'
SMALLER = '["add",["cosh",4005],["mul",-1,["sinh",4005]]]'
NOTHING = '["add",["pow",["sin",["decimal",13,1]],2],["pow",["cos",["decimal",13,1]],2],-1]'
LOGARITHM = '["ln",["add",1,["decimal",1,50]]]'
E_TO_MINUS_400_5 = '["decimal",116160907895652397521834638143,203]'
# How many numbers, and how many polynomials, `make test-bridge` draws for
# the probe.
PROBED = 48
PROBED_ROOTS = 3


def approximate(expression, digits="10"):
    return bridge.reply(request(expression, "approximate", digits))


def approximately(structure):
    return ('{"version":3,"forms":[{"expression":%s,"approximate":true}],"checked":"no"}' % structure).encode("utf-8")


def exactly(structure):
    return ('{"version":3,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}' % structure).encode("utf-8")


def text(number):
    return sympy.sstr(number, full_prec=True)


class DecimalsTests(unittest.TestCase):
    def test_a_number_whose_terms_cancel_is_given_its_digits_and_not_what_rounding_left(self):
        # SymPy's own 30 digits of e^(−400.5) are what rounding left of two
        # terms that are the same for 174 digits.
        small = sympy.cosh(sympy.Rational(801, 2)) - sympy.sinh(sympy.Rational(801, 2))
        self.assertGreater(abs(sympy.N(small, 30)), 1)
        self.assertEqual(approximate(SMALL), approximately(E_TO_MINUS_400_5))
        self.assertIn(b'{"expression":%s,"approximate":true}' % E_TO_MINUS_400_5.encode("utf-8"), forms(SMALL))
        # SymPy gives ln(1 + 10⁻⁵⁰) as 0.
        self.assertEqual(sympy.N(sympy.log(1 + sympy.Rational(1, 10**50)), 30), 0)
        self.assertEqual(approximate(LOGARITHM), approximately('["decimal",100000000000000000000000000000,79]'))
        for value, digits in (
                (sympy.tan(sympy.pi / 2 - sympy.Rational(1, 10**40)), "1.00000000000000000000000000000e+40"),
                ((1 - sympy.cos(sympy.Rational(1, 10**20))) * 10**40, "0.500000000000000000000000000000"),
                (sympy.exp(1000) + 1 - sympy.exp(1000), "1.00000000000000000000000000000"),
                (sympy.sqrt(10**60 + 1) - 10**30, "5.00000000000000000000000000000e-31"),
                (sympy.erf(30) - 1, "-2.56465620375611160003339727750e-393"),
                (sympy.exp(sympy.pi * sympy.sqrt(163)) - 640320**3 - 744, "-7.49927402801814311120646143663e-13"),
                # A working to 50 digits is at a pole of the gamma function.
                (sympy.gamma(-1 + sympy.Rational(1, 10**60)), "-1.00000000000000000000000000000e+60"),
                (sympy.sqrt(2), "1.41421356237309504880168872421"), (sympy.pi, "3.14159265358979323846264338328")):
            with self.subTest(value):
                self.assertEqual(text(decimals.decimal(value, 30)), digits)
        self.assertEqual(text(decimals.decimal(sympy.pi, 60)),
                         "3.14159265358979323846264338327950288419716939937510582097494")

    def test_a_number_that_is_shown_to_be_0_is_an_exact_0(self):
        self.assertEqual(approximate(NOTHING), exactly("0"))
        self.assertEqual(forms(NOTHING), (
            '{"version":3,"forms":[{"expression":["add",-1,["pow",["cos",["div",13,10]],2],'
            '["pow",["sin",["div",13,10]],2]],"approximate":false},{"expression":0,"approximate":false}],'
            '"checked":"no"}').encode("utf-8"))
        for value in (sympy.exp(sympy.I * sympy.pi) + 1, (sympy.sqrt(2) + sympy.sqrt(3)) ** 2 - 5 - 2 * sympy.sqrt(6),
                      sympy.Pow(sympy.sqrt(2), 2, evaluate=False) - 2):
            with self.subTest(value):
                self.assertIs(decimals.decimal(value, 30), sympy.S.Zero)

    def test_a_number_not_told_from_0_and_not_shown_to_be_0_has_no_decimal(self):
        # e^(−4005) is not told from 0 in 3200 digits.
        self.assertEqual(approximate(SMALLER), coding.failure("could-not-do-this"))
        self.assertEqual(forms(SMALLER), exactly('["add",["mul",-1,["sinh",4005]],["cosh",4005]]'))
        # Workings that never agree, whatever they are of.
        turns = iter(range(1, 100))
        with patch.attribute(decimals, "worked", lambda value, digits: sympy.Float(next(turns), digits)):
            with self.assertRaises(Failed) as raised:
                decimals.decimal(sympy.sqrt(2), 30)
        self.assertEqual(raised.exception.key, "could-not-do-this")
        # And one that SymPy says holds few digits, though two workings agree.
        with patch.attribute(decimals, "worked", lambda value, digits: sympy.Float("0.50390625", 3)):
            with self.assertRaises(Failed):
                decimals.decimal(sympy.sqrt(2), 30)

    def test_no_node_of_a_number_is_used_that_two_workings_do_not_show(self):
        tiny = sympy.Rational(1, 10**3300)
        # SymPy works ln(1 + 10⁻³³⁰⁰) out as 0 to any digits here, and says
        # it holds them all: every working of this number, which is 2, is 1.
        two = 1 + 10**3300 * sympy.log(1 + tiny)
        self.assertTrue(all(sympy.N(two, digits) - 1 == 0 for digits in (50, 3200)))
        self.assertEqual(sympy.N(sympy.log(1 + tiny), 3200), 0)
        small = '["ln",["add",1,["pow",10,-3300]]]'
        for expression in ('["add",1,["mul",["pow",10,3300],%s]]' % small, '["add",1,%s]' % small, small):
            with self.subTest(expression):
                self.assertEqual(approximate(expression), coding.failure("could-not-do-this"))
        # What rounding left of two terms is no number to take a function
        # of: SymPy's own tanh(cosh 600 − sinh 600), which is 10⁻²⁶¹, is −1.
        lost = sympy.tanh(sympy.cosh(600) - sympy.sinh(600))
        self.assertEqual(sympy.N(lost, 30) + 1, 0)
        t, u = sympy.Rational(1, 10**130), sympy.Rational(1, 10**1000)
        far = sympy.Rational(1668037, 1000)
        for value, digits in (
                (lost, "2.65039655300431081633867944727e-261"),
                (1 + 1 / ((1 - sympy.cos(t)) / t**2), "3.00000000000000000000000000000"),
                (sympy.atan((1 - sympy.cos(u)) / u**2), "0.463647609000806116214256231461"),
                (1 + 1 / (sympy.cosh(far) - sympy.sinh(far)), "2.62581854029585004316130200286e+724"),
                # The height of √(cosh x − sinh x) at 160 and of cos(eˣ(cosh x − sinh x)) at 200.
                (sympy.sqrt(sympy.cosh(160) - sympy.sinh(160)), "1.80485138784541517231212835735e-35"),
                (sympy.cos(sympy.exp(200) * (sympy.cosh(200) - sympy.sinh(200))), "0.540302305868139717400936607443")):
            with self.subTest(value):
                self.assertEqual(text(decimals.decimal(value, 30)), digits)
        self.assertNotEqual(text(sympy.N(sympy.sqrt(sympy.cosh(160) - sympy.sinh(160)), 10)), "1.804851388e-35")
        # The nodes are each number made of numbers, the number last, and
        # what is worked out whole; one that is not CHEAP is dear.
        integral = sympy.Integral(x**x, (x, 0, 1))
        nodes = decimals._nodes(sympy.gamma(sympy.sqrt(2)) + integral)
        self.assertEqual(set(nodes[:3]), {sympy.sqrt(2), sympy.gamma(sympy.sqrt(2)), integral})
        self.assertLess(nodes.index(sympy.sqrt(2)), nodes.index(sympy.gamma(sympy.sqrt(2))))
        self.assertEqual(nodes[3], sympy.gamma(sympy.sqrt(2)) + integral)
        self.assertEqual([decimals._is_dear(node) for node in (sympy.sqrt(2), sympy.gamma(sympy.sqrt(2)), integral,
                                                               sympy.erf(sympy.sqrt(2)), sympy.pi)],
                         [False, True, True, False, False])
        self.assertEqual([decimals._is_whole(node) for node in (sympy.sqrt(2), sympy.gamma(sympy.sqrt(2)), integral)],
                         [False, False, True])
        # A node is worked out from the number as written, so that SymPy
        # takes more digits where terms cancel: Γ(1 + 10⁻²⁰⁰) − 1 has its
        # digits in workings to 200 and 400.
        self.assertEqual(text(decimals.decimal(sympy.gamma(1 + sympy.Rational(1, 10**200)) - 1, 30)),
                         "-5.77215664901532860606512090082e-201")
        self.assertEqual(text(decimals.decimal(1 - sympy.besselj(0, sympy.Rational(1, 10**100)), 30)),
                         "2.50000000000000000000000000000e-201")

    def test_what_two_workings_make_the_same_number_is_moved_and_worked_out_again(self):
        tiny = sympy.Rational(1, 10**3300)
        # Every working makes (1 + 10⁻³³⁰⁰) to the power 10³³⁰⁰ + ½ 1: it is e.
        power = sympy.Pow(1 + tiny, sympy.Integer(10) ** 3300 + sympy.Rational(1, 2), evaluate=False)
        self.assertEqual(sympy.N(power, 100) - 1, 0)
        with self.assertRaises(Failed):
            decimals.decimal(power, 30)
        # tanh 5000 is 1 in every working, and 1 less 10⁻⁴³⁴³: what does
        # not turn on that is given, and what does is not.
        self.assertEqual(text(decimals.decimal(sympy.tanh(5000), 30)), "1." + "0" * 29)
        self.assertEqual(text(decimals.decimal(sympy.exp(sympy.tanh(5000)), 30)), "2.71828182845904523536028747135")
        for value in (sympy.tanh(5000) ** (sympy.Integer(10) ** 4343 + sympy.Rational(1, 3)),
                      sympy.acos(sympy.tanh(5000)), 1 / (1 - sympy.tanh(5000))):
            with self.subTest(value):
                with self.assertRaises(Failed):
                    decimals.decimal(value, 30)
        # A base that comes to exactly 1 is told from 1 by a later working:
        # tanh 1000 is 1 less 2·10⁻⁸⁶⁹.
        self.assertEqual(text(decimals.decimal(sympy.tanh(1000) ** 2, 30)), "1." + "0" * 29)
        self.assertEqual(text(decimals.decimal(1 - sympy.tanh(1000), 30)), "5.15307174592229930438030099901e-869")
        # asin is real up to 1: an imaginary part that the first workings
        # cannot see is found by later ones, and one that none can see
        # leaves the number with no decimal.
        self.assertEqual(text(decimals.decimal(sympy.asin(1 + sympy.Rational(1, 10**250)), 30)),
                         "1.57079632679489661923132169164 - 1.41421356237309504880168872421e-125*I")
        with self.assertRaises(Failed):
            decimals.decimal(sympy.asin(1 + sympy.Rational(1, 10**4000)), 30)
        self.assertTrue(decimals._is_same(sympy.Float(1, 50), sympy.Float(1, 100)))
        self.assertFalse(decimals._is_same(sympy.Float(1, 50) / 3, sympy.Float(1, 100) / 3))
        self.assertFalse(decimals._is_same(sympy.S.Zero, sympy.S.Zero))
        moved = decimals._nudged(sympy.Float(2, 100), 50, 1)
        self.assertLess(abs(moved - 2 - sympy.Rational(2, 10**50)), sympy.Rational(1, 10**95))

    def test_an_exact_0_is_shown_by_steps_that_are_bounded(self):
        half = sympy.Rational(64, 25)
        for value in (sympy.cosh(half) - (sympy.exp(half) + sympy.exp(-half)) / 2,
                      sympy.sinh(half) - (sympy.exp(half) - sympy.exp(-half)) / 2,
                      sympy.tan(half) - sympy.sin(half) / sympy.cos(half),
                      sympy.log(2) + sympy.log(3) - sympy.log(6),
                      sympy.sqrt(5 + 2 * sympy.sqrt(6)) - sympy.sqrt(2) - sympy.sqrt(3)):
            with self.subTest(value):
                self.assertTrue(decimals._is_shown_zero(value))
                self.assertIs(decimals.decimal(value, 30), sympy.S.Zero)
        # A node that is 0 is 0 in what holds it.
        nothing = sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1
        self.assertEqual(text(decimals.decimal(5 + nothing * 10**60, 30)), "5." + "0" * 29)
        self.assertEqual(text(decimals.decimal(sympy.exp(nothing) + sympy.sqrt(2), 30)),
                         "2.41421356237309504880168872421")
        with self.assertRaises(Failed) as raised:
            decimals.decimal(1 / nothing, 30)
        self.assertEqual(raised.exception.key, "not-defined")
        # What these steps do not show is not said to be 0, and has no decimal.
        machin = sympy.atan(sympy.Rational(1, 2)) + sympy.atan(sympy.Rational(1, 3)) - sympy.pi / 4
        self.assertFalse(decimals._is_shown_zero(machin))
        with self.assertRaises(Failed):
            decimals.decimal(machin, 30)
        # Nothing is expanded to more terms than MOST_TERMS, and nothing
        # larger than LARGEST is tried.
        wide = (sympy.sin(1) + sympy.cos(1) + sympy.sqrt(2) + sympy.pi) ** 40
        self.assertGreater(decimals._spread(wide), decimals.MOST_TERMS)
        self.assertEqual(decimals._spread((sympy.sin(1) + sympy.cos(1)) ** 3 * (sympy.sqrt(2) + 1)), 8)
        with patch.attribute(sympy, "expand", None):
            self.assertFalse(decimals._is_shown_zero(wide - wide.subs(sympy.pi, sympy.E)))
            self.assertFalse(decimals._is_shown_zero(sympy.Add(*[sympy.sin(k) ** 2 for k in range(1, 500)])))
        # Nor is what is small as it is typed and large once its functions
        # are written as powers of e: a sine nested 9 deep, less the same of
        # 1 + 10⁻³³⁰⁰, is 20 operations typed and 6,000 written so.
        def nested(number, depth):
            return number if depth == 0 else sympy.sin(nested(number, depth - 1))
        deep = nested(sympy.Integer(1), 9) - nested(1 + sympy.Rational(1, 10**3300), 9)
        self.assertLess(deep.count_ops(), 25)
        self.assertGreater(decimals._size_written(deep), 5 * decimals.LARGEST)
        self.assertEqual(decimals._size_written(sympy.tan(sympy.sin(x) + 1)), 1 + 4 * (1 + (1 + 2 * 1) + 1))
        with patch.attribute(sympy, "expand", None), patch.attribute(sympy.Basic, "rewrite", None):
            self.assertFalse(decimals._is_shown_zero(deep))
        # One that is within the bound typed and past it once written is
        # written and not expanded.
        shallow = nested(sympy.Integer(1), 6) - nested(1 + sympy.Rational(1, 10**3300), 6)
        self.assertLessEqual(decimals._size_written(shallow), decimals.LARGEST)
        self.assertGreater(shallow.rewrite(sympy.exp).count_ops(), decimals.LARGEST)
        with patch.attribute(sympy, "expand", None):
            self.assertFalse(decimals._is_shown_zero(shallow))
        with self.assertRaises(Failed):
            decimals.decimal(deep, 30)
        # The logarithm of a whole number of thousands of digits is not expanded.
        self.assertFalse(decimals._is_shown_zero(sympy.log(1 + sympy.Rational(1, 10**3300))))

    def test_each_part_of_a_complex_number_is_held_to_the_same(self):
        third = '["div",1,3]'
        real = '["add",["pow",["add",1,%s],%s],["pow",["add",1,["mul",-1,%s]],%s]]' % (I, third, I, third)
        # SymPy gives this real number an imaginary part of what rounding left.
        value = (1 + sympy.I) ** sympy.Rational(1, 3) + (1 - sympy.I) ** sympy.Rational(1, 3)
        self.assertNotEqual(sympy.im(sympy.N(value, 30)), 0)
        self.assertEqual(approximate(real), approximately('["decimal",216843016298270236375933201652,29]'))
        self.assertEqual(approximate('["mul",%s,%s]' % (I, SMALL)),
                         approximately('["mul",%s,%s]' % (E_TO_MINUS_400_5, I)))
        self.assertEqual(approximate('["add",2,["mul",%s,%s]]' % (I, LOGARITHM)), approximately(
            '["add",["decimal",200000000000000000000000000000,29],'
            '["mul",["decimal",100000000000000000000000000000,79],%s]]' % I))
        self.assertEqual(approximate('["asin",2]'), approximately(
            '["add",["decimal",157079632679489661923132169164,29],'
            '["mul",["decimal",-131695789692481670862504634731,29],%s]]' % I))
        # e^(10 acosh(−9)) is real, as acosh(−9) is a logarithm and πi: the
        # imaginary part that rounding leaves of it is shown to be 0.
        tenth = sympy.exp(10 * sympy.acosh(-9))
        self.assertNotEqual(sympy.im(sympy.N(tenth, 100)), 0)
        self.assertEqual(text(decimals.decimal(tenth, 30)), "3461452808001.99999999999971110")
        # And asin 2 + acos 2 is π/2: the imaginary parts cancel.
        self.assertEqual(text(decimals.decimal(sympy.asin(2) + sympy.acos(2), 30)), "1.57079632679489661923132169164")
        # A part that is 0 in every working is left out beside one that is given.
        self.assertIsNone(sympy.besselj(0, sympy.Rational(101, 2)).is_real)
        self.assertEqual(text(decimals.decimal(sympy.besselj(0, sympy.Rational(101, 2)), 30)),
                         "0.0955198915497005670836928693423")
        # Digits that two workings agree on are given, whatever SymPy takes
        # the number for: it takes atanh(1 − 10⁻⁷⁰) for 0.
        near = sympy.atanh(1 - sympy.Rational(1, 10**70))
        self.assertEqual([signs.SYMPYS(near, positive) for positive in (True, False)], [False, False])
        self.assertEqual(text(decimals.decimal(near, 30)), "80.9370518450715715953383169747")
        self.assertTrue(sympy.sqrt(2).is_real)
        with patch.attribute(decimals, "worked", lambda value, digits: sympy.Float(2, digits) * (1 + sympy.I)):
            self.assertEqual(text(sympy.im(decimals.decimal(sympy.sqrt(2), 30))), "2." + "0" * 29)
        # And what is shown to be 0 is not 0 where the last working is not
        # small.
        nothing = sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1
        def left(part):
            return lambda value, digits: sympy.N(value, digits) if value != nothing \
                else sympy.Float(sympy.Rational(3, 10 ** (digits // part)), 1)
        with patch.attribute(decimals, "worked", left(1)):
            self.assertIs(decimals.decimal(nothing, 30), sympy.S.Zero)
        with patch.attribute(decimals, "worked", left(4)):
            with self.assertRaises(Failed):
                decimals.decimal(nothing, 30)

    def test_a_decimal_is_rounded_once_in_decimal(self):
        for digits, given, rounded in (
                (5, "0.1234550001", "0.12346"), (5, "0.1234449999", "0.12344"), (5, "0.1234549999", "0.12345"),
                (5, "-0.1234550001", "-0.12346"), (3, "9.9950001", "10.0"), (3, "0.0999500001", "0.100"),
                (3, "99949", "9.99e+4"), (3, "99950", "1.00e+5"), (4, "1.00004e-300", "1.000e-300"),
                (4, "1.00006e+300", "1.000e+300"), (1, "0.25", "0.3"), (2, "0.125", "0.13"), (2, "-2.25", "-2.3")):
            with self.subTest(given):
                self.assertEqual(text(decimals._rounded(sympy.Float(given, 80), digits)),
                                 text(sympy.Float(rounded, digits)))
        # The digits a float of 30 is written with are those it was made from.
        third = decimals._rounded(sympy.Float(1, 100) / 3, 30)
        self.assertEqual(text(third), "0." + "3" * 30)
        self.assertEqual(text(decimals._rounded(sympy.Float(2, 100) / 3, 30)), "0." + "6" * 29 + "7")

        # A number past 10 to the power 100,000 is not written out to be
        # read, and one that no decimal holds is not rounded at all.
        far = sympy.Float(10, 60) ** -99980
        self.assertEqual(decimals._rounded(far, 5)._prec, sympy.Float(1, 5)._prec)
        self.assertLess(abs(decimals._rounded(far, 5) / far - 1), sympy.Rational(1, 10**4))
        # A large number is rounded up to the digits a reply has bytes for,
        # and a small one down to the places a decimal is read with.
        large = sympy.Float(10, 60) ** 100040
        self.assertLess(abs(decimals._rounded(large, 5) / large - 1), sympy.Rational(1, 10**4))
        for beyond in (sympy.Float(2, 60) ** -(10**35), sympy.Float(2, 60) ** (10**35), sympy.Float(10, 60) ** 2000100,
                       sympy.Float(10, 60) ** -100040):
            with self.assertRaises(Failed) as refused:
                decimals._rounded(beyond, 5)
            self.assertEqual(refused.exception.key, "too-large")
        self.assertEqual(text(decimals._written(12346, 4, 5)), "1.2346")
        self.assertEqual(approximate('["exp",["mul",-1,["pow",10,35]]]'), coding.failure("too-large"))

    def test_two_workings_show_the_digits_they_agree_on_and_no_more_than_sympy_says_they_hold(self):
        one = sympy.Float("1.2345678901234567890123456789", 50)
        self.assertEqual(decimals._agreed(one, one), 50 - decimals.SPARE)
        self.assertEqual(decimals._agreed(one, one + sympy.Float("1e-20", 50)), 20 - decimals.SPARE)
        self.assertEqual(decimals._agreed(sympy.Float("0.5039", 3), sympy.Float("0.5039", 50)), 3 - decimals.SPARE)
        self.assertEqual(decimals._agreed(sympy.S.Zero, one), 0)
        self.assertEqual(decimals._agreed(one, sympy.S.Zero), 0)
        root = sympy.sqrt(2)
        self.assertEqual(list(decimals._workings(root, 30)), [50, 100, 200, 400, 800, 1600, 3200])
        self.assertEqual(list(decimals._workings(root, 1000)), [1020, 2040])
        self.assertEqual(list(decimals._workings(root, 3000)), [3020, 6040])
        # A dear node has two workings that cost little first, and no
        # working past the work that is allowed.
        self.assertEqual(list(decimals._workings(sympy.gamma(root), 30)), [35, 43, 100, 200, 400])
        self.assertEqual(list(decimals._workings(sympy.sin(sympy.gamma(root) + 1) ** 2, 30)), [35, 43, 100, 200, 400])
        three = sympy.gamma(root) + sympy.gamma(root + 1) * sympy.gamma(root + 2)
        self.assertEqual(list(decimals._workings(three, 30)), [35, 43, 100, 200])
        self.assertEqual(list(decimals._workings(sympy.Add(*[sympy.sin(k) for k in range(1, 400)]), 30)),
                         [50, 100, 200, 400, 800, 1600])
        self.assertEqual(list(decimals._workings(sympy.Integral(x**x, (x, 0, 1)) * sympy.gamma(root), 30)), [35, 43])

    def test_what_sympy_left_undone_is_worked_out_in_few_workings_and_given_to_the_digits_shown(self):
        # Of this sum SymPy holds 19 digits at 35. Its second working is
        # not SymPy's (test_sums.py), and there is no third.
        calls = []

        def slowly(value, digits):
            calls.append(digits)
            return sympy.Float("10.584448464950809826386400792", 19)
        total = sympy.Sum(1 / n ** sympy.Rational(11, 10), (n, 1, sympy.oo))
        with patch.attribute(decimals, "worked", slowly):
            self.assertEqual(text(decimals.decimal(total, 30)), "10.58444846495081")
        self.assertEqual(calls, [35])
        # Where the two workings do not show 15 digits there is no decimal.
        calls.clear()
        with patch.attribute(decimals, "worked", lambda value, digits: slowly(value, digits) + digits):
            with self.assertRaises(Failed):
                decimals.decimal(total, 30)
        self.assertEqual(calls, [35])
        # An integral has two workings, each SymPy's, and stands as each in
        # what holds it.
        calls.clear()
        integral = sympy.Integral(x**x, (x, 0, 1))

        def counted(value, digits):
            calls.extend(digits for _ in value.atoms(sympy.Integral))
            return sympy.N(value, digits)
        with patch.attribute(decimals, "worked", counted):
            self.assertEqual(text(decimals.decimal(2 * sympy.sin(integral) + 1, 30)), "2.41142814538098227817384063003")
        self.assertEqual(calls, [35, 43])
        # SymPy's own two workings of this product agree on 30 digits of
        # 4.76846198…: it is 4.76846205…, and has no decimal here, as the
        # sum of the logarithms has none. One SymPy has right is given.
        product = sympy.Product(1 + 1 / 2**n, (n, 0, sympy.oo))
        self.assertEqual(text(sympy.N(product, 35))[:31], text(sympy.N(product, 43))[:31])
        self.assertEqual(text(sympy.N(product, 35))[:10], "4.76846198")
        for value in (product, sympy.Sum(sympy.log(1 + 1 / 2**n), (n, 1, sympy.oo)),
                      sympy.Product(sympy.tanh(n), (n, 1, sympy.oo))):
            with self.subTest(value):
                with self.assertRaises(Failed):
                    decimals.decimal(value, 30)
        self.assertEqual(text(decimals.decimal(sympy.Product(1 - 1 / 2**n, (n, 1, sympy.oo)), 30)),
                         "0.288788095086602421278899721929")
        # An integral SymPy works out as a function it does not know to be
        # real takes two workings, and not all of them.
        closed = sympy.integrate(sympy.exp(-x) / (1 + x**3), (x, 0, sympy.oo))
        self.assertIsNone(closed.is_real)
        calls.clear()
        with patch.attribute(decimals, "worked", lambda value, digits: calls.append(digits) or sympy.N(value, digits)):
            self.assertEqual(text(decimals.decimal(closed, 30)), "0.628255438979621124148059802884")
        self.assertEqual(sorted(set(calls)), [35, 43])
        # Through the bridge: an integral SymPy cannot work out exactly.
        self.assertEqual(approximate('["integral",["pow","x","x"],"x",0,1]'),
                         approximately('["decimal",783430510712134407059264386527,30]'))
        # mpmath's 0.504 for this integral holds 3 digits, at any digits asked for.
        swings = sympy.Integral(sympy.sin(1 / x), (x, 0, 1))
        self.assertLess(sympy.N(swings, 50)._prec, 20)
        with self.assertRaises(Failed):
            decimals.decimal(swings, 30)
        # SymPy's 1.013895 for this sum, which is 1.013959…, holds 7 digits by its own count.
        self.assertEqual(approximate('["sum",["div",["sin","n"],["pow","n",2]],"n",1,["constant","infinity"]]'),
                         coding.failure("could-not-do-this"))
        # An integral or a sum is known to be real from its limits and its body.
        self.assertTrue(decimals._is_real(sympy.Integral(x**x, (x, 0, 1)) + 1))
        self.assertTrue(decimals._is_real(total))
        self.assertTrue(decimals._is_real(sympy.Integral(sympy.exp(-x**2), (x, -sympy.oo, sympy.oo))))
        self.assertFalse(decimals._is_real(sympy.Integral(sympy.sqrt(x), (x, -1, 1))))
        self.assertFalse(decimals._is_real(sympy.Integral(x**x, (x, 0, sympy.I))))
        self.assertFalse(decimals._is_real(sympy.Integral(x**2, (x, 0, 1)) * sympy.I))
        self.assertFalse(decimals._is_real(sympy.Integral(x**2, x)))

    def test_a_coordinate_of_a_marked_point_has_a_decimal_that_is_shown_or_none(self):
        small = sympy.cosh(sympy.Rational(801, 2)) - sympy.sinh(sympy.Rational(801, 2))
        self.assertEqual(points._coordinate(small), (
            '{"forms":[{"expression":["add",["mul",-1,["sinh",["div",801,2]]],["cosh",["div",801,2]]],'
            '"approximate":false},{"expression":%s,"approximate":true}],"checked":"symbolically"}' % E_TO_MINUS_400_5))
        smaller = sympy.cosh(4005) - sympy.sinh(4005)
        self.assertEqual(points._coordinate(smaller), (
            '{"forms":[{"expression":["add",["mul",-1,["sinh",4005]],["cosh",4005]],"approximate":false}],'
            '"checked":"symbolically"}'))
        self.assertIn('{"expression":["decimal",141421356237309504880168872421,29],"approximate":true}',
                      points._coordinate(sympy.sqrt(2)))

    def test_a_number_that_holds_a_whole_number_too_long_for_text_has_its_decimal(self):
        # The interpreter turns no whole number of more than 4,300 digits
        # into text, in the app and here. If this runner lifts that limit,
        # what follows shows nothing of the app.
        self.assertEqual(sys.get_int_max_str_digits(), 4300)
        with self.assertRaises(ValueError):
            str(2**100000)
        with self.assertRaises(ValueError):
            sympy.Float(sympy.Integer(2) ** 100000, 30)
        # ln(2¹⁰⁰⁰⁰⁰), ln(5000!), sin(2⁴⁰⁰⁰⁰), sin(4000!), (−2)^(100001/3),
        # (2π)⁴⁰⁰⁰⁰, (5000/e)⁵⁰⁰⁰ and π·10⁵⁰⁰⁰: each said the engine could
        # not do it.
        for expression, digits in (
                ('["ln",["pow",2,100000]]', "693147180559945309417232121458,25]"),
                ('["ln",["factorial",5000]]', "375911435088767665691732208814,25]"),
                ('["sin",["pow",2,40000]]', "-257784928614375152652463927219,30]"),
                ('["sin",["factorial",4000]]', "-912713978032350401089673620462,30]"),
                ('["pow",-2,["div",100001,3]]', "-271351440398703220677560218465" + "0" * 10005 + ",0]"),
                ('["pow",["mul",2,["constant","pi"]],40000]', "156579291857764832339518484344" + "0" * 31898 + ",0]"),
                ('["pow",["div",5000,["constant","e"]],5000]', "238567985774856062391023916778" + "0" * 16294 + ",0]"),
                ('["mul",["constant","pi"],["pow",10,5000]]', "314159265358979323846264338328" + "0" * 4971 + ",0]")):
            with self.subTest(expression):
                self.assertEqual(approximate(expression), approximately('["decimal",' + digits))
        # A number shown to be a whole number of 12,042 digits, 2⁴⁰⁰⁰⁰ and
        # cosh 1 − sinh 1 − 1/e, which is 0, has that number's digits.
        nothing = '["cosh",1],["mul",-1,["sinh",1]],["mul",-1,["exp",-1]]'
        self.assertEqual(approximate('["add",["pow",2,40000],%s]' % nothing),
                         approximately('["decimal",158426037257307868005973615116' + "0" * 12012 + ",0]"))
        # A fraction is the float `sympy.Float` makes of it, where that makes one.
        for fraction in (sympy.S.Zero, sympy.Rational(1, 3), sympy.Integer(7), sympy.Rational(-22, 7),
                         sympy.Integer(10) ** 40 + 1, sympy.Rational(10**60 + 1, 10**60), sympy.Integer(2) ** 4000,
                         sympy.Integer(3) ** 2000 + 1, sympy.Rational(-(7**900), 10**700)):
            for digits in (15, 35, 70, 140):
                with self.subTest(fraction=fraction, digits=digits):
                    ours, sympys = decimals._float(fraction, digits), sympy.Float(fraction, digits)
                    self.assertIsInstance(ours, sympy.Float)
                    self.assertEqual((ours._mpf_, ours._prec), (sympys._mpf_, sympys._prec))
        # A number with 0 in it, as J₀(2) has.
        self.assertEqual(approximate('["besselj",0,2]'), approximately('["decimal",223890779141235668051827454650,30]'))

    def test_a_number_with_no_finite_value_says_so(self):
        for expression, key in (('["div",1,0]', "not-defined"), ('["gamma",-1]', "not-defined"),
                                ('["exp",["constant","infinity"]]', "not-finite"),
                                ('["sqrt","x"]', "could-not-do-this"),
                                ('["matrix",[1,2],[3,["sqrt",2]]]', "could-not-do-this")):
            with self.subTest(expression):
                self.assertEqual(approximate(expression), coding.failure(key))
        self.assertEqual(approximate('["div",1,3]'), exactly('["div",1,3]'))

    def test_a_decimal_root_keeps_an_imaginary_part_that_is_small_and_loses_one_that_is_0(self):
        cubic = '["add",["pow","x",3],["mul",-3,"x"],1]'
        # x² − 2x + 1 + 2·10⁻¹⁰⁰ has the roots 1 ± √2·10⁻⁵⁰i, which come after
        # the real roots, as roots that are not real do.
        near = '["add",["pow","x",2],["mul",-2,"x"],1,["decimal",2,100]]'
        one, small = '["decimal",100000000000000000000000000000,29]', '["decimal",141421356237309504880168872421,79]'
        less = small.replace(",1", ",-1")
        self.assertEqual(bridge.reply(request('["eq",["mul",%s,%s],0]' % (near, cubic), "solve", '"x"')), (
            '{"version":3,"forms":[{"expression":["list",'
            '["eq","x",["decimal",-187938524157181676810821855465,29]],'
            '["eq","x",["decimal",347296355333860697703433253539,30]],'
            '["eq","x",["decimal",153208888623795607040478530111,29]],'
            '["eq","x",["add",%s,["mul",%s,%s]]],["eq","x",["add",%s,["mul",%s,%s]]]],'
            '"approximate":true}],"checked":"numerically"}' % (one, less, I, one, small, I)).encode("utf-8"))
        # SymPy's own decimal of such a root, with what is small cut off, is 1.
        self.assertEqual(sympy.im(sympy.N(1 + sympy.I / 10**50, 30, chop=True)), 0)
        # Four real roots, each written with cube roots of complex numbers.
        reply = bridge.reply(request('["eq",["add",["pow","x",4],["mul",-10,["pow","x",2]],"x",1],0]', "solve", '"x"'))
        self.assertEqual(reply, (
            '{"version":3,"forms":[{"expression":["list",'
            '["eq","x",["decimal",-319608932793112603735072726394,29]],'
            '["eq","x",["decimal",-270997410319676985372419959473,30]],'
            '["eq","x",["decimal",373170591867730943162081792319,30]],'
            '["eq","x",["decimal",309391614638307207956106543109,29]]],'
            '"approximate":true}],"checked":"numerically"}').encode("utf-8"))

    def test_one_in_the_last_digit_of_a_decimal(self):
        for given, digits, last in (("125.991438318411148001609694453", 30, "1e-27"), ("9.99", 3, "0.01"),
                                    ("10.0", 3, "0.1"), ("0.00100", 3, "0.00001"), ("-3.5e+40", 2, "1e39"),
                                    ("1.000000000000000", 16, "1e-15"), ("9.99999999999999e-5", 15, "1e-19")):
            with self.subTest(given):
                self.assertEqual(decimals.last_place(sympy.Float(given, digits)), sympy.Rational(last))
        self.assertEqual(decimals.last_place(sympy.S.Zero), 0)
        self.assertEqual(decimals.last_place(decimals.decimal(sympy.sqrt(2), 30)), sympy.Rational(1, 10**29))
        # x⁵ − 2(1000x − 1)² = 0 has two roots 4·10⁻¹¹ apart and three of size 126.
        reply = bridge.reply(request('["eq",["add",["pow","x",5],["mul",-2,["pow",["add",["mul",1000,"x"],-1],2]]],0]',
                                     "solve", '"x"'))
        for root in (b'["eq","x",["decimal",999999977639321475002012195654,33]]',
                     b'["eq","x",["decimal",100000002236068102499798780436,32]]',
                     b'["eq","x",["decimal",125991438318411148001609694453,27]]'):
            self.assertIn(root, reply)
        self.assertTrue(reply.endswith(b'"approximate":true}],"checked":"numerically"}'))

    def test_the_probe_finds_no_wrong_digit_and_no_false_zero(self):
        counts, wrong = probe_decimals.run(PROBED, forms=False)
        self.assertEqual(wrong, [])
        self.assertGreater(counts.get("right", 0), PROBED * 9 // 10)
        counts, wrong = probe_decimals.roots(PROBED_ROOTS)
        self.assertEqual(wrong, [])
        self.assertEqual(sum(counts.values()), PROBED_ROOTS)
        # The probe tells a false zero, a wrong digit and a part left out.
        true = (sympy.Float("1.5", 50), sympy.S.Zero)
        for structure, approximate, verdict in (
                (["decimal", 15, 1], True, "a part of 2 digits"), (["decimal", 0, 3], True, "a false zero: ≈ 0"),
                (0, False, "a false zero: exact 0"), (["decimal", 150000000000000, 14], True, "right"),
                (["decimal", 150000000000001, 14], True, 'a wrong digit: ["decimal", 150000000000001, 14]'),
                (["add", ["decimal", 150000000000000, 14], ["mul", ["decimal", 100000000000000, 20], probe_decimals.I]],
                 True, 'a wrong digit: ["add", ["decimal", 150000000000000, 14], ["mul", ["decimal", '
                 '100000000000000, 20], ["constant", "i"]]]')):
            with self.subTest(structure):
                self.assertEqual(probe_decimals.judged(structure, approximate, true, False), verdict)
        self.assertEqual(probe_decimals.judged(["mul", ["decimal", 150000000000000, 14], probe_decimals.I], True,
                                               true, False), "a part left out that is not 0")
        nothing = (sympy.S.Zero, sympy.S.Zero)
        self.assertEqual(probe_decimals.judged(["decimal", 0, 3], True, nothing, True), "≈ 0 of 0")


if __name__ == "__main__":
    unittest.main()
