"""A power or a factorial of numbers that would take long to make is
refused before it is made, wherever it would be made; one that SymPy makes
in no time is made, whatever its size; and what is held for Approximate
has no digit that is not right."""

import os
import unittest

import bridge
import sympy

from bridge import build, coding, sizes, state
from bridge.tests import patch, replies
from bridge.tests.test_coding import request
from bridge.tests.test_state import stopped

x = sympy.Symbol("x")
# 1.000001, and its power 10⁸, a fraction of 600 million digits.
NEAR_ONE = '["decimal",1000001,6]'
POWER = '["pow",%s,100000000]' % NEAR_ONE
TOO_LARGE = coding.failure("too-large")
# The seconds of the processor's time a request that is refused may take.
SOON = 2
# The first 30 digits of e, and of e less e/(2·10²⁵), which 1 + 10⁻²⁵ to
# the power 10²⁵ is to 49 digits.
E = "271828182845904523536028747135"
E_LESS = "271828182845904523536028733544"


def asked(operation, expression, arguments=""):
    """The reply as replies.py says it, and the seconds of the processor's time the bridge took to give it."""
    data = ('{"version":6,"forms":%s}' % expression).encode("utf-8") if operation == "forms" \
        else request(expression, operation, arguments)
    before = sum(os.times()[:2])
    reply = bridge.reply(data)
    seconds = sum(os.times()[:2]) - before
    return replies.said(data, reply), seconds


def exact(structure):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}' % structure).encode("utf-8")


def approximately(structure):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":true}],"checked":"no"}' % structure).encode("utf-8")


def near(places):
    """1 + 10^−places, to the power 10^places."""
    return '["pow",["add",1,["div",1,["pow",10,%d]]],["pow",10,%d]]' % (places, places)


class SizesTests(unittest.TestCase):
    def assertRefusedSoon(self, operation, expression, arguments=""):
        reply, seconds = asked(operation, expression, arguments)
        self.assertEqual(reply, TOO_LARGE, (operation, expression))
        self.assertLess(seconds, SOON, (operation, expression))

    def test_the_bits_counted_are_never_a_bit_under_and_little_over(self):
        for base, exponent in ((sympy.Rational(1000001, 10**6), 500), (sympy.Integer(7), 1183), (sympy.Rational(-3, 8), 999),
                               (sympy.Integer(10), 300), (sympy.Rational(1, 999), -77), (sympy.Integer(2), 1000),
                               (sympy.Integer(3), 12345), (sympy.Integer(2**64 + 1), 50), (sympy.Integer(2**64 - 1), 50)):
            with self.subTest(base=base, exponent=exponent):
                counted = sizes.bits(base, sympy.Integer(exponent))
                has = (max(abs(base.p), base.q) ** abs(exponent)).bit_length()
                self.assertGreaterEqual(counted, has - 1)
                self.assertLess(counted, has * 26 // 25 + 1)
        # A root has the bits of what is under it, over its index.
        self.assertEqual(sizes.bits(sympy.Integer(2), sympy.Rational(2001, 2)), 1000)
        # A power of 0, 1 or −1 has none, nor has a number to a power of 1 or
        # less either way, nor what is not fractions.
        for base in (0, 1, -1):
            self.assertEqual(sizes.bits(sympy.Integer(base), sympy.Integer(10) ** 30), 0)
        large = sympy.Integer(3) ** 1200000
        for exponent in (1, -1, sympy.Rational(1, 2), sympy.Rational(-2, 3)):
            self.assertEqual(sizes.bits(large, sympy.Rational(exponent)), 0)
        self.assertEqual(sizes.bits(sympy.sqrt(2), sympy.Integer(10) ** 30), 0)
        self.assertEqual(sizes.bits(sympy.Integer(2), x), 0)
        # 2 to a power is counted exactly, and the bound is where it says.
        self.assertFalse(sizes.is_past(sympy.Integer(2), sympy.Integer(sizes.MOST_BITS)))
        self.assertTrue(sizes.is_past(sympy.Integer(2), sympy.Integer(sizes.MOST_BITS + 1)))
        self.assertTrue(sizes.is_past(sympy.Rational(1, 2), sympy.Integer(-sizes.MOST_BITS - 1)))
        # A square is a power as any is: of what has more than half the bits.
        self.assertFalse(sizes.is_past(sympy.Integer(2) ** 2400000, sympy.Integer(2)))
        self.assertTrue(sizes.is_past(sympy.Integer(2) ** 2600000, sympy.Integer(2)))
        # The bound is on the count: 3 to the power 3,100,000 has 4,913,384
        # bits, which is under it, and its count is over.
        self.assertFalse(sizes.is_past(sympy.Integer(3), sympy.Integer(3000000)))
        self.assertTrue(sizes.is_past(sympy.Integer(3), sympy.Integer(3100000)))
        self.assertLess(sizes.SYMPYS[0](sympy.Integer(3), sympy.Integer(3100000)).p.bit_length(), sizes.MOST_BITS)
        # A power that is not a whole number has the lower bound: two such
        # are slow to add.
        near_one = sympy.Rational(1000001, 10**6)
        self.assertFalse(sizes.is_past(near_one, sympy.Integer(100000)))
        self.assertTrue(sizes.is_past(near_one, sympy.Integer(101000)))
        self.assertTrue(sizes.is_past(sympy.Integer(3), sympy.Integer(-1300000)))
        self.assertFalse(sizes.is_past(sympy.Integer(3), sympy.Integer(1300000)))
        # For Approximate any power past the lower bound is held: a quotient
        # of two whole powers that share no factor is as slow to make.
        self.assertTrue(sizes.is_past(sympy.Integer(3), sympy.Integer(1300000), held=True))
        self.assertFalse(sizes.is_past(sympy.Integer(3), sympy.Integer(1200000), held=True))
        self.assertFalse(sizes.is_past(sympy.Integer(2), "x", held=True))
        # A factorial's bits are counted to within a twentieth of what it has.
        for number in (10000, 65535, 65536, 131071, 131072, 10**6, 10**9):
            with self.subTest(number):
                # By Stirling's formula: SymPy's logarithm of Γ makes the factorial.
                has = ((number * (sympy.log(number) - 1) + sympy.log(2 * sympy.pi * number) / 2) / sympy.log(2)).evalf(20)
                counted = number * (number.bit_length() - 2)
                self.assertLess(abs(counted / has - 1), sympy.Rational(1, 20))
        self.assertFalse(sizes.is_past_factorial(sympy.Integer(290000)))
        self.assertTrue(sizes.is_past_factorial(sympy.Integer(300000)))
        self.assertFalse(sizes.is_past_factorial(sympy.Integer(-10**9)))
        self.assertFalse(sizes.is_past_factorial(sympy.Rational(10**9, 3)))
        # Γ of a whole number and a half is made up to 20,000½ either way.
        self.assertFalse(sizes.is_past_half(sympy.Rational(40001, 2)))
        self.assertTrue(sizes.is_past_half(sympy.Rational(40003, 2)))
        self.assertTrue(sizes.is_past_half(sympy.Rational(-40003, 2)))
        self.assertFalse(sizes.is_past_half(sympy.Rational(40003, 3)))
        self.assertFalse(sizes.is_past_half(sympy.Integer(10) ** 9))

    def test_what_is_made_at_the_bound_takes_under_a_second_or_so(self):
        # A power of 3 of MOST_BITS bits, the largest factorial let through,
        # and a power of 1.000001 at its own bound, each by SymPy's own
        # function: 0.4 s, 0.7 s and 0.2 s on a Mac.
        for made, most in ((lambda: sizes.SYMPYS[0](sympy.Integer(3), sympy.Integer(sizes.MOST_BITS * 1000 // 1585)), sizes.MOST_BITS),
                           (lambda: sizes.SYMPYS[2](sympy.factorial, sympy.Integer(294117)), sizes.MOST_BITS),
                           (lambda: sizes.SYMPYS[1](sympy.Rational(1000001, 10**6), sympy.Integer(100000)), sizes.MOST_FRACTION)):
            before = sum(os.times()[:2])
            self.assertGreater(made().q.bit_length() + made().p.bit_length(), most * 97 // 100)
            self.assertLess(sum(os.times()[:2]) - before, 6)
        self.assertFalse(sizes.is_past_factorial(sympy.Integer(294117)))
        self.assertTrue(sizes.is_past_factorial(sympy.Integer(294118)))
        # At this bound no factorial is made that is past it in bits.
        self.assertLess(sizes.SYMPYS[2](sympy.factorial, sympy.Integer(294117)).p.bit_length(), sizes.MOST_BITS)

    def test_sympy_still_makes_these_by_the_functions_stood_in_for(self):
        # If a later SymPy makes a power or a factorial another way, these
        # are no longer asked, and sizes.py is to be looked at again.
        made = []
        own = (sympy.Integer._eval_power, sympy.Rational._eval_power, sympy.factorial.eval, sympy.gamma.eval)
        try:
            sympy.Integer._eval_power = lambda self, exponent: made.append("whole") or sizes.SYMPYS[0](self, exponent)
            sympy.Rational._eval_power = lambda self, exponent: made.append("fraction") or sizes.SYMPYS[1](self, exponent)
            sympy.factorial.eval = classmethod(lambda cls, n: made.append("factorial") or sizes.SYMPYS[2](cls, n))
            sympy.gamma.eval = classmethod(lambda cls, n: made.append("gamma") or sizes.SYMPYS[3](cls, n))
            sympy.core.cache.clear_cache()
            self.assertEqual(sympy.Pow(3, 5), 243)
            self.assertEqual(sympy.Pow(sympy.Rational(3, 2), 2), sympy.Rational(9, 4))
            self.assertEqual((x**7).subs(x, 2), 128)
            self.assertEqual(sympy.factorial(5), 120)
            self.assertEqual(sympy.gamma(6), 120)
            self.assertEqual(sympy.gamma(sympy.Rational(5, 2)), 3 * sympy.sqrt(sympy.pi) / 4)
            self.assertEqual(sympy.gamma(x).subs(x, sympy.Rational(3, 2)), sympy.sqrt(sympy.pi) / 2)
        finally:
            sympy.Integer._eval_power, sympy.Rational._eval_power, sympy.factorial.eval, sympy.gamma.eval = own
        # Γ(6) is made as 5!, and Γ of a half with powers of whole numbers.
        self.assertEqual(made[:6], ["whole", "fraction", "whole", "factorial", "gamma", "factorial"])
        self.assertGreaterEqual(made.count("gamma"), 3)

    def test_one_that_would_take_long_to_make_is_refused_as_the_request_is_built(self):
        for expression in (
                POWER, '["pow",%s,1000000]' % NEAR_ONE, '["pow",["decimal",1001,3],["factorial",10]]',
                '["pow",2,["pow",10,9]]', '["pow",["pow",3000,3000],3000]', '["pow",2,["pow",2,["pow",2,10]]]',
                '["pow",2,["add",["pow",10,9],["div",1,2]]]', '["pow",4,["div",["add",["pow",10,9],1],2]]',
                '["root",2,["decimal",1,9]]', '["pow",["decimal",1,9],-1000000000]', '["div",1,%s]' % POWER,
                '["factorial",10000000]', '["factorial",300000]', '["gamma",10000000]', '["gamma",300001]',
                '["mul","x",%s]' % POWER, '["matrix",[1,%s]]' % POWER, '["sin",%s]' % POWER,
                '["factorial",["pow",10,["pow",10,5]]]', '["gamma",["pow",10,["pow",10,5]]]',
                # Γ(1000000.5) and Γ(−1000000.5), each made one odd number at a time.
                '["gamma",["decimal",10000005,1]]', '["gamma",["decimal",-10000005,1]]'):
            with self.subTest(expression):
                self.assertRefusedSoon("simplify", expression)
        for operation, arguments in (("expand", ""), ("factor", ""), ("differentiate", '"x"'), ("integrate", '"x"'),
                                     ("solve", '"x"'), ("series", '"x",3'), ("substitute", '"x",2'), ("forms", "")):
            with self.subTest(operation):
                expression = '["eq","x",%s]' % POWER if operation == "solve" else POWER
                self.assertRefusedSoon(operation, expression, arguments)
        with self.assertRaises(sizes.TooLarge):
            build.build(coding.structure(["pow", 2, ["pow", 10, 9]]))

    def test_one_that_sympy_makes_in_no_time_is_made_whatever_its_size(self):
        # Each was refused when the bound was 10,000 digits, the most that
        # is read back, and each answer is short.
        many = '["pow",10,6000]'
        for operation, expression, arguments, found in (
                ("simplify", '["div",["factorial",5000],["mul",["factorial",2],["factorial",4998]]]', "", "12497500"),
                ("simplify", '["div",["factorial",5000],["factorial",4998]]', "", "24995000"),
                ("simplify", '["div",["pow",2,40000],["pow",2,39999]]', "", "2"),
                ("simplify", '["pow",["pow",2,40000],["div",1,40000]]', "", "2"),
                ("simplify", '["pow",-1,["pow",10,40000]]', "", "1"),
                ("simplify", '["add",["pow",["pow",2,1000],1000],["mul",-1,["pow",2,1000000]]]', "", "0"),
                ("product", '["product",["add",1,["mul",-1,["div",1,["pow","k",2]]]],"k",2,5000]', "", '["div",5001,10000]'),
                ("product", '["product",["add",1,["div",1,"k"]],"k",1,4000]', "", "4001"),
                ("substitute", '["div",["factorial","n"],["factorial",["add","n",-1]]]', '"n",5000', "5000"),
                ("substitute", '["mul",0,["pow","x",["pow",9,9]]]', '"x",9', "0"),
                ("simplify", '["pow",1,["pow",10,9]]', "", "1"), ("simplify", '["pow",-1,["add",["pow",10,9],1]]', "", "-1"),
                ("simplify", '["pow",0,["pow",10,9]]', "", "0"), ("simplify", '["gamma",5]', "", "24"),
                ("simplify", '["pow","x",100000000]', "", '["pow","x",100000000]'),
                ("solve", '["eq",["add",["pow","x",2],["mul",-1,["add",%s,1],"x"],%s],0]' % (many, many), '"x"',
                 '["list",["eq","x",1],["eq","x",1%s]]' % ("0" * 6000)),
                ("eigenvalues", '["matrix",[%s,1],[1,%s]]' % (many, many), "",
                 '["list",%s,1%s1]' % ("9" * 6000, "0" * 5999))):
            with self.subTest(expression):
                reply, seconds = asked(operation, expression, arguments)
                self.assertIn(b'"forms":[{"expression":%s,"approximate":false}],' % found.encode("utf-8"), reply)
                self.assertLess(seconds, SOON)
        for expression in ('["factorial",5000]', '["pow",2,40000]', '["ln",["pow",10,50000]]', '["pow",%s,1000]' % NEAR_ONE,
                           '["gamma",["decimal",100005,1]]'):
            with self.subTest(expression):
                self.assertIn(b'"approximate":false', asked("simplify", expression)[0])
        for expression in ('["pow",["sqrt",2],100000]', '["pow",["mul",2,["constant","pi"]],40000]',
                           '["pow",["div",5000,["constant","e"]],5000]', '["factorial",3249]',
                           '["ln",["pow",2,100000]]', '["sin",["pow",2,40000]]', '["pow",-2,["div",100001,3]]',
                           '["pow",["div",["factorial",3249],["factorial",3246]],["div",1,10000]]'):
            with self.subTest(expression):
                reply, seconds = asked("approximate", expression, "10")
                self.assertIn(b'"forms"', reply)
                self.assertLess(seconds, SOON)

    def test_one_that_sympy_would_make_while_it_works_is_refused(self):
        for operation, expression, arguments in (
                ("substitute", '["pow","x",100000000]', '"x",%s' % NEAR_ONE),
                ("expand", '["pow",["mul",%s,"x"],1000000]' % NEAR_ONE, ""),
                ("product", '["product",%s,"k",1,100000000]' % NEAR_ONE, ""),
                ("sum", '["sum",["pow",2,"k"],"k",1,100000000]', ""),
                ("substitute", '["factorial","x"]', '"x",10000000'),
                ("substitute", '["gamma","x"]', '"x",["decimal",10000005,1]'),
                ("simplify", '["mul",["pow",3,1200000],["pow",["pow",3,1200000],3]]', "")):
            with self.subTest(expression):
                self.assertRefusedSoon(operation, expression, arguments)
        # Each of these typed is a power of 370 million digits, or of 31
        # million, that 0 times it, less itself or over itself would hide.
        tower, twice = '["pow",9,["pow",9,9]]', '["pow",["pow",3000,3000],3000]'
        for expression in ('["mul",0,%s]' % tower, '["add",%s,["mul",-1,%s]]' % (tower, tower),
                           '["div",%s,%s]' % (twice, twice)):
            with self.subTest(expression):
                self.assertRefusedSoon("simplify", expression)
        # A number squared 12 times over is refused at the square that
        # passes the bound, and not made to 4,096 times its bits.
        squared = '["pow",3,1000000]'
        for _ in range(12):
            squared = '["pow",%s,2]' % squared
        self.assertRefusedSoon("simplify", squared)
        # By SymPy itself, wherever it is.
        with self.assertRaises(sizes.TooLarge):
            sympy.Integer(2) ** (sympy.Integer(10) ** 9)
        with self.assertRaises(sizes.TooLarge):
            (x ** (10**8)).subs(x, sympy.Rational(1000001, 10**6))
        with self.assertRaises(sizes.TooLarge):
            sympy.factorial(10**7)
        self.assertEqual(sympy.Integer(1) ** (sympy.Integer(10) ** 9), 1)
        # The reciprocal and the roots of a number SymPy holds are no new power.
        held = sympy.Integer(3) ** 1200000
        self.assertEqual((1 / held).q, held)
        self.assertEqual(sympy.sqrt(held), sympy.Integer(3) ** 600000)

    def test_approximate_of_a_power_that_is_held_has_no_digit_that_is_not_right(self):
        # 1.000001 to the power 10⁸ is e¹⁰⁰ less a little, and 1 + 10⁻ⁿ to
        # the power 10ⁿ is e less e/(2·10ⁿ): rounded to the digits asked
        # for before it is raised, each base is 1 and its power 1.
        for expression, found in (
                (POWER, '["decimal",26879827394087344246158930004700000000000000,0]'),
                ('["add",1,["mul",2,%s]]' % POWER, '["decimal",53759654788174688492317860009400000000000000,0]'),
                ('["sqrt",%s]' % POWER, '["decimal",518457591265547429694277407764,8]'),
                ('["mul",%s,["pow",%s,-99999999]]' % (POWER, NEAR_ONE), '["decimal",100000100000000000000000000000,29]'),
                (near(25), '["decimal",%s,29]' % E_LESS), (near(30), '["decimal",%s,29]' % E),
                (near(33), '["decimal",%s,29]' % E), (near(40), '["decimal",%s,29]' % E), (near(150), '["decimal",%s,29]' % E),
                # The real root of a number below 0 is taken before it is held.
                ('["pow",["decimal",-10000001,7],["div",10000001,3]]', '["decimal",-139561244834629603189113393240,29]'),
                ('["pow",["decimal",-10000001,7],10000001]', '["decimal",-271828196437313552569517734563,29]'),
                ('["pow",["decimal",-10000001,7],10000000]', '["decimal",271828169254496627119855022578,29]'),
                # 10⁶! over its Stirling's formula, 1 + 1/(12·10⁶) and a little, and over 999,999!.
                ('["div",["factorial",1000000],["mul",["pow",1000000,1000000],["exp",-1000000],'
                 '["sqrt",["mul",2,["constant","pi"],1000000]]]]', '["decimal",100000008333333680555287422817,29]'),
                ('["div",["factorial",1000000],["factorial",999999]]', '["decimal",100000000000000000000000000000,23]')):
            with self.subTest(expression):
                reply, seconds = asked("approximate", expression, "10")
                self.assertEqual(reply, approximately(found))
                self.assertLess(seconds, SOON)
        self.assertIn(b'["decimal",151480577269824444911793409446', asked("approximate", '["pow",["decimal",1001,3],["factorial",10]]', "10")[0])
        # A held power of a long base: (10³⁵⁰⁰⁰⁰)² over 10⁶⁹⁹⁹⁹⁰ is 10¹⁰. mpmath, given the
        # base whole for its logarithm, took 0.1 s each of 290 times.
        reply, seconds = asked("approximate", '["div",["pow",["pow",10,350000],2],["pow",10,699990]]', "10")
        self.assertEqual(reply, approximately('["decimal",100000000000000000000000000000,19]'))
        self.assertLess(seconds, SOON)
        held = build.build(coding.structure(["pow", ["decimal", 1000001, 6], 100000000]), held=True)
        self.assertIsInstance(held, sizes.Held)
        self.assertTrue(held.is_number)
        self.assertEqual(2 * held * held, 2 * held**2)
        # What is exactly the same is cancelled: this is 10⁻⁴⁰ and no more.
        self.assertEqual(asked("approximate", '["add",%s,["mul",-1,%s],["decimal",1,40]]' % (POWER, POWER), "10")[0],
                         exact('["div",1,1%s]' % ("0" * 40)))

    def test_two_that_are_held_and_cancel_are_not_shown_as_0(self):
        # 2·2⁹⁹⁹⁹⁹⁹⁹ − 2¹⁰⁰⁰⁰⁰⁰⁰ + 1 is 1 and 3⁶⁰⁰⁰⁰⁰⁰ − 3·3⁵⁹⁹⁹⁹⁹⁹ + 5 is 5:
        # two workings of terms of millions of digits show nothing of either.
        for expression in ('["add",["mul",2,["pow",2,9999999]],["mul",-1,["pow",2,10000000]],1]',
                           '["add",["pow",3,6000000],["mul",-3,["pow",3,5999999]],5]'):
            with self.subTest(expression):
                reply, seconds = asked("approximate", expression, "10")
                self.assertEqual(reply, coding.failure("could-not-do-this"))
                self.assertLess(seconds, SOON)
        # Under the bound they are made, and the answers are exact.
        self.assertEqual(asked("approximate", '["add",["mul",2,["pow",2,39999]],["mul",-1,["pow",2,40000]],1]', "10")[0],
                         exact("1"))

    def test_a_held_power_worked_out_from_its_base_rounded_first_is_not_shown(self):
        # As it was once worked out: the base to the digits asked for, then
        # raised. Two such workings agree on few digits or none, and no
        # more than they agree on is shown (decimals.py).
        def lossy(self, prec):
            base, exponent = self.args
            return sympy.Pow(base._evalf(prec), exponent)._evalf(prec)
        with patch.attribute(sizes.Held, "_eval_evalf", lossy):
            for places in (25, 33, 40):
                with self.subTest(places):
                    reply = asked("approximate", near(places), "10")[0]
                    self.assertIn(reply, (approximately('["decimal",%s,29]' % (E_LESS if places == 25 else E)),
                                          coding.failure("could-not-do-this")))

    def test_what_is_held_is_a_number_for_arithmetic_and_for_nothing_else(self):
        huge = '["pow",2,10000000]'
        for expression in ('["factorial",%s]' % huge, '["gamma",%s]' % huge, '["sin",%s]' % POWER, '["erf",%s]' % POWER,
                           '["pow",2,%s]' % POWER, '["pow",%s,%s]' % (POWER, POWER), '["pow",%s,["pow",10,30]]' % POWER,
                           '["pow",%s,["constant","pi"]]' % POWER, '["exp",%s]' % POWER,
                           '["sum",["div",%s,["pow","k",2]],"k",1,["constant","infinity"]]' % POWER,
                           '["factorial",["factorial",1000000]]',
                           # An exponent of more than 4,096 bits, a factorial of a number past 2⁶⁴, and a root that is not real.
                           near(3300), '["div",["factorial",["pow",10,30]],["factorial",["add",["pow",10,30],-1]]]',
                           '["pow",["decimal",-10000001,7],["div",10000001,2]]'):
            with self.subTest(expression):
                self.assertRefusedSoon("approximate", expression, "10")
        with self.assertRaises(sizes.TooLarge):
            build.build(coding.structure(["factorial", ["pow", 2, 10000000]]), held=True)

    def test_a_decimal_too_large_to_write_is_refused_before_it_is_written(self):
        # Each is a number of hundreds of millions of digits.
        for expression in ('["pow",7,["pow",10,9]]', '["factorial",10000000]',
                           '["pow",["cosh",["div",44,87]],["sinh",["decimal",2276,2]]]',
                           '["pow",2,["add",["pow",10,9],["div",1,2]]]', '["pow",["div",44,87],["pow",10,9]]'):
            with self.subTest(expression):
                self.assertRefusedSoon("approximate", expression, "10")
        # And before it is rounded: e to the power e²⁰, e⁹⁰⁰⁰ and e¹⁰⁰⁰⁰, and
        # e to the power −e⁹⁰⁰⁰. None was rounded in 20 s.
        for expression in ('["exp",["exp",20]]', '["exp",["exp",9000]]', '["exp",["exp",10000]]',
                           '["exp",["mul",-1,["exp",9000]]]', '["exp",["mul",-1,["exp",20]]]'):
            with self.subTest(expression):
                self.assertRefusedSoon("approximate", expression, "10")
        # What a reply has the bytes for is written, as it was: a decimal
        # just past 100,030 digits, e to the power 300,000 and π·10¹⁵⁰⁰⁰⁰.
        for expression, digits in (('["mul",["constant","pi"],["pow",10,100031]]', 100032), ('["exp",300000]', 130289),
                                   ('["mul",["constant","pi"],["pow",10,150000]]', 150001)):
            with self.subTest(expression):
                reply = asked("approximate", expression, "10")[0]
                self.assertIn(b'"approximate":true', reply)
                self.assertGreater(len(reply), digits)
                self.assertLess(len(reply), digits + 200)
        # Either side of the line, for a large number and for a small one:
        # a reply holds MAXIMUM_BYTES, and a decimal is read with MAXIMUM_PLACES.
        self.assertEqual(coding.MAXIMUM_BYTES, 2_000_000)
        self.assertIn(b'"approximate":true', asked("approximate", '["mul",["constant","pi"],["pow",10,1990000]]', "10")[0])
        self.assertRefusedSoon("approximate", '["mul",["constant","pi"],["pow",10,2010000]]', "10")
        self.assertIn(b'"approximate":true', asked("approximate", '["div",["constant","pi"],["pow",10,99960]]', "10")[0])
        self.assertRefusedSoon("approximate", '["div",["constant","pi"],["pow",10,100100]]', "10")
        self.assertRefusedSoon("approximate", '["div",["constant","pi"],["pow",10,1999000]]', "10")

    def test_a_sum_with_a_held_number_in_it_is_used_only_once_its_side_of_0_is_shown(self):
        # 4³⁰⁰⁰⁰⁰⁰ and 2⁶⁰⁰⁰⁰⁰⁰ are one number, each held as it is written.
        four, two = '["pow",4,3000000]', '["pow",2,6000000]'

        def less(by):
            """(4³⁰⁰⁰⁰⁰⁰ − 2⁶⁰⁰⁰⁰⁰⁰·(1 + by))/4³⁰⁰⁰⁰⁰⁰, which is −by."""
            return '["div",["add",%s,["mul",-1,%s,["add",1,%s]]],%s]' % (four, two, by, four)
        # The cube root of a number below 0 is real, where SymPy's 2 digits
        # of the difference say nothing and its own root is complex.
        for by, found in (('["pow",10,-115]', '["decimal",-464158883361277889241007635092,68]'),
                          ('["pow",10,-30]', '["decimal",-100000000000000000000000000000,39]'),
                          ('["mul",-1,["pow",10,-30]]', '["decimal",100000000000000000000000000000,39]')):
            with self.subTest(by):
                self.assertEqual(asked("approximate", '["root",%s,3]' % less(by), "10")[0], approximately(found))
        # A difference the decimals show nothing of could not be worked
        # out, and is not guessed at: 10⁻³⁰⁰ is past what they show.
        self.assertEqual(asked("approximate", '["root",%s,3]' % less('["pow",10,-300]'), "10")[0],
                         coding.failure("could-not-do-this"))
        # One that is 0 is not 0 unseen: 0 over it is not 0, and it over
        # itself is not 1.
        nothing = '["add",%s,["mul",-1,%s]]' % (four, two)
        lost = '["add",["factorial",2000001],["mul",-2000001,["factorial",2000000]]]'
        for expression in (nothing, '["div",0,%s]' % nothing, '["div",%s,%s]' % (nothing, nothing), '["mul",0,%s]' % nothing,
                           '["sqrt",%s]' % nothing, '["div",0,%s]' % lost):
            with self.subTest(expression):
                reply, seconds = asked("approximate", expression, "10")
                self.assertEqual(reply, coding.failure("could-not-do-this"))
                self.assertLess(seconds, SOON)
        # What is exactly the same is cancelled as it was, and 0 over 0 is not defined.
        same = '["add",%s,["mul",-1,%s]]' % (four, four)
        self.assertEqual(asked("approximate", same, "10")[0], exact("0"))
        self.assertEqual(asked("approximate", '["div",0,%s]' % same, "10")[0], coding.failure("not-defined"))
        # One that is not real has no side to show: it is used once its
        # decimals tell it from 0, and one with i in it that is 0 is not.
        power, unit = POWER, '["constant","i"]'
        self.assertIn(b'["constant","i"]', asked("approximate", '["add",%s,%s]' % (power, unit), "10")[0])
        self.assertIn(b'["decimal",299554254305000225966147952159,15]',
                      asked("approximate", '["root",["add",%s,%s],3]' % (power, unit), "10")[0])
        both = '["div",["add",%s,["mul",-1,%s,["add",1,["pow",10,-115]]],["mul",%s,["pow",10,-200],%s]],%s]' % (
            four, two, unit, four, four)
        self.assertIn(b'["decimal",-100000000000000000000000000000,144]', asked("approximate", both, "10")[0])
        unreal = '["add",["mul",%s,%s],["mul",-1,%s,%s]]' % (four, unit, two, unit)
        for expression in (unreal, '["div",0,%s]' % unreal, '["root",%s,3]' % unreal,
                           '["div",0,["mul",%s,["add",1,%s]]]' % (nothing, unit)):
            with self.subTest(expression):
                self.assertEqual(asked("approximate", expression, "10")[0], coding.failure("could-not-do-this"))
        # One whose side is shown is used: its magnitude, and its root that is not real.
        twice = '["add",%s,["mul",-2,%s]]' % (four, two)
        self.assertEqual(asked("approximate", '["div",["abs",%s],%s]' % (twice, four), "10")[0],
                         approximately('["decimal",100000000000000000000000000000,29]'))
        self.assertIn(b'["constant","i"]', asked("approximate", '["sqrt",%s]' % twice, "10")[0])

    def test_a_held_power_beside_a_template_has_its_decimal_and_inside_one_is_too_large(self):
        # Beside an integral, a sum, a product or a limit, the side of 0 a
        # held sum is on is asked once that is a number typed in its place.
        infinity = '["constant","infinity"]'
        squares = '["sum",["div",1,["pow","n",2]],"n",1,%s]' % infinity
        sinc = '["limit",["div",["sin","x"],"x"],"x",0]'
        most = '["decimal",26879827394087344246158930004700000000000000,0]'
        for expression, found in (
                ('["add",%s,%s]' % (POWER, squares), most), ('["add",%s,%s]' % (sinc, POWER), most),
                ('["add",%s,["integral","x","x",0,1]]' % POWER, most),
                ('["mul",%s,%s]' % (POWER, squares), '["decimal",44215543791534459733456227235300000000000000,0]')):
            with self.subTest(expression):
                self.assertEqual(asked("approximate", expression, "10")[0], approximately(found))
        # One with no value gives the whole its sentence, as it does beside any number.
        harmonic = '["sum",["div",1,"n"],"n",1,%s]' % infinity
        self.assertEqual(asked("approximate", '["add",%s,%s]' % (POWER, harmonic), "10")[0],
                         coding.failure("does-not-converge"))
        self.assertEqual(asked("approximate", '["add",["mul",0,["limit",["div",1,["pow","x",2]],"x",0]],%s]' % POWER, "10")[0],
                         coding.failure("not-defined"))
        # Inside one, a held number is too large, as it is to any function.
        for expression in ('["sum",["div",%s,["pow","n",2]],"n",1,%s]' % (POWER, infinity),
                           '["integral",["mul","x",%s],"x",0,1]' % POWER, '["limit",["mul","x",%s],"x",1]' % POWER):
            with self.subTest(expression):
                self.assertRefusedSoon("approximate", expression, "10")

    def test_the_logarithm_of_a_power_that_is_held_is_its_exponent_times_that_of_its_base(self):
        for expression, found in (
                # ln(2^82589933), log(2^82589933) and ln(1.000001^100000000).
                ('["ln",["pow",2,82589933]]', '["decimal",572469792015847855884334699567,22]'),
                ('["log",["pow",2,82589933]]', '["decimal",248620471728784974259626159948,22]'),
                ('["ln",%s]' % POWER, '["decimal",999999500000333333083333533333,28]'),
                # ln(2000000!), by Γ.
                ('["ln",["factorial",2000000]]', '["decimal",270173236503158829604994769084,22]')):
            with self.subTest(expression):
                reply, seconds = asked("approximate", expression, "10")
                self.assertEqual(reply, approximately(found))
                self.assertLess(seconds, SOON)
        self.assertEqual(asked("approximate", '["log",["pow",10,9999999]]', "10")[0], exact("9999999"))
        # 3³⁰⁰⁰⁰⁰⁰/2⁴⁷⁰⁰⁰⁰⁰ less 5²⁰⁰⁰⁰⁰⁰/7¹⁷⁰⁰⁰⁰⁰, each power under the bound for a
        # whole number and held all the same: made, the two took over 90 s to subtract.
        quotient = '["add",["div",["pow",3,3000000],["pow",2,4700000]],["mul",-1,["div",["pow",5,2000000],["pow",7,1700000]]]]'
        reply, seconds = asked("approximate", quotient, "10")
        self.assertIn(b'{"expression":["decimal",608889206655529414382893873631', reply)
        self.assertLess(seconds, SOON)
        # A factorial over factorials is exact, as one divides the other: 131072!/131069!.
        self.assertEqual(asked("approximate", '["div",["factorial",131072],["factorial",131069]]', "10")[0],
                         exact("2251748274339840"))
        # Of a sum of held numbers, and where nothing is held, it is as it was.
        self.assertRefusedSoon("approximate", '["ln",["add",["pow",2,10000000],1]]', "10")
        self.assertRefusedSoon("simplify", '["ln",["pow",2,82589933]]')

    def test_a_long_fraction_has_the_float_mpmath_gives_it_and_at_once(self):
        # mpmath takes the noughts off the end of each part 8 bits at a time.
        slow = []

        def mpmaths(numerator, denominator, precision, rounding="d"):
            slow.append(max(abs(numerator), denominator).bit_length())
            return sizes.SYMPYS[5](numerator, denominator, precision, rounding)
        for numerator, denominator in ((3**3000 * 2**900, 7**2900), (-(7**2900), 3**3000 * 2**70), (10**3000 + 1, 3 * 10**3000),
                                       (2**5000 + 1, 2**4999 * 3), (5**2000, 2**6000 * 7)):
            for precision in (53, 120, 933):
                for rounding in ("d", "n"):
                    with self.subTest(numerator=numerator.bit_length(), precision=precision, rounding=rounding):
                        self.assertEqual(sizes.fraction(numerator, denominator, precision, rounding),
                                         mpmaths(numerator, denominator, precision, rounding))
        self.assertIs(sympy.core.evalf.from_rational, sizes.fraction)
        # SymPy still makes a fraction's float through the two it stands in
        # for: if a later SymPy does not, sizes.py is to be looked at again.
        long = sympy.Rational(3**3000, 7**2900)
        with patch.attribute(sizes, "SYMPYS", sizes.SYMPYS[:5] + (lambda *_: self.fail("mpmath's, of a long fraction"),)):
            self.assertEqual(sympy.N(long, 20)._prec, sympy.Float(1, 20)._prec)
            self.assertEqual(sympy.Float(long, 20), sympy.N(long, 20))
        del slow[:]
        # A held factorial over exact ones: 600000!/(250000!)², whose
        # denominator ends in half a million noughts in binary.
        with patch.attribute(sizes, "SYMPYS", sizes.SYMPYS[:5] + (mpmaths,)):
            reply, seconds = asked(
                "approximate", '["div",["factorial",600000],["mul",["factorial",250000],["factorial",250000]]]', "10")
        self.assertIn(b'"approximate":true', reply)
        self.assertLess(seconds, 3 * SOON)
        self.assertEqual([size for size in slow if size > sizes.LONG], [])
        # A short one is still mpmath's.
        self.assertEqual(sizes.fraction(1, 3, 53), sizes.SYMPYS[5](1, 3, 53))

    def test_a_request_stopped_partway_leaves_the_engine_to_take_the_next(self):
        # Each of the requests above, stopped as an interrupt stops one,
        # and after it one that is answered. The integral of x to the power
        # 10⁷ is slow in SymPy's polynomials, and is stopped there.
        state.record()
        landed = 0
        for operation, expression, arguments in (
                ("simplify", POWER, ""), ("approximate", POWER, "10"), ("approximate", '["factorial",10000000]', "10"),
                ("approximate", near(25), "10"),
                ("substitute", '["pow","x",100000000]', '"x",%s' % NEAR_ONE),
                ("approximate", '["pow",7,["pow",10,9]]', "10"),
                ("simplify", '["integral",["pow","x",10000000],"x",0,%s]' % NEAR_ONE, "")):
            for after in (20, 200, 2000, 20000):
                with self.subTest(expression=expression, after=after):
                    if stopped(request(expression, operation, arguments), after):
                        landed += 1
                        state.restore()
                    self.assertEqual(asked("simplify", '["pow",2,10]')[0], exact("1024"))
        self.assertGreater(landed, 10)
        # The functions that stand in for SymPy's are still in place.
        self.assertEqual(asked("simplify", POWER)[0], TOO_LARGE)


if __name__ == "__main__":
    unittest.main()
