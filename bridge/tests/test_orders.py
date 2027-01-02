"""A request has one reply, whatever process answers it (bridge/orders.py):
SymPy asks its facts in one order, draws its points from a generator seeded
as each request starts, and numbers the names it makes from one number."""

import os
import unittest

import sympy
import sympy.core.cache
import sympy.core.random
import sympy.ntheory.primetest

from bridge import orders, reals
from bridge.tests import fixture, patch, replies
from bridge.tests.test_coding import request

# The names of the module `sympy.core.assumptions`, where SymPy looks its
# shuffle up each time it asks a fact.
FACTS = sympy.core.assumptions.__globals__
# Facts of a whole number that SymPy has no direct answer to.
OF_A_WHOLE_NUMBER = ("negative", "positive", "zero", "nonnegative", "nonpositive", "nonzero", "even", "odd", "real",
                     "finite", "rational", "irrational", "imaginary", "algebraic", "transcendental", "complex",
                     "integer", "noninteger", "extended_negative", "extended_positive")
SAMPLE = b'{"version":6,"sample":["sin",["pow","x",2]],"variable":"x","values":[],"points":[-1.5,0.0,0.25,2.0]}'
POINTS = b'{"version":6,"points":["add",["pow","x",3],["mul",-3,"x"],1],"variable":"x","places":[[-2.0,-1.0],[0.0,1.0]]}'
# Requests whose reply turned on the order SymPy drew: √(x²) of a number
# that is not real came back as it was, as the number and as minus the
# number, from one process to the next (#331).
TURNED = (request('["sqrt",["pow",["atanh",["add",1,["decimal",1,20]]],2]]'),
          request('["sqrt",["pow",["acosh",["add",1,["mul",-1,["pow",10,-10]]]],2]]'),
          request('["sqrt",["pow","x",2]]', "substitute", '"x",["atanh",["add",1,["decimal",1,10]]]'),
          request('["div",["atanh",["add",1,["decimal",1,20]]],["abs",["atanh",["add",1,["decimal",1,20]]]]]'))
# Numbers that are real, or not, by a little or by a lot: v over |v| and
# the root of v² turned on the order for some of them.
NUMBERS = ('["atanh",["add",1,["decimal",1,20]]]', '["acos",["add",1,["decimal",1,40]]]',
           '["acosh",["add",1,["mul",-1,["pow",10,-10]]]]', '["asin",["add",1,["decimal",1,20]]]', '["atanh",2]',
           '["ln",-3]', '["acosh",["div",3,10]]', '["acos",["div",9999999999,10000000000]]')
# Solves beside one that ended in 0.16 s in some processes and not in 30 s
# in others (#331), each of which ends.
SUM = '["sum",["mul","a",["pow","k",2]],"k",1,3]'
SOLVES = ('["eq",["pow","y",2],["sin",%s]]' % SUM, '["eq",["pow","y",2],["cos",["add",%s,"a"]]]' % SUM,
          '["eq",["pow","y",2],["add",["sin","a"],1]]', '["eq",["pow","y",3],["sin",["mul",15,"a"]]]')
# Solves that solve's own method is asked of (stands.py): it draws points for the names, makes letters
# for the pieces, and asks SymPy facts of its candidates.
LN = '["ln","y"]'
OF_THE_METHOD = ('["eq",["pow",["add",%s,1],7],2]' % LN, '["eq",["add",["pow",%s,9],%s],1]' % (LN, LN),
                 '["eq",["pow",["add",%s,"b"],7],"c"]' % LN,
                 '["eq",["add",["pow",["sec","y"],2],["mul",-1,["pow",["tan","y"],2]]],2]',
                 '["eq",["add",["mul",5,["acosh","y"]],9],8]', '["eq",["add",["sqrt","y"],["sqrt",["add","y",1]]],-1]',
                 # With other names, where it writes each solution a few ways and holds it to points.
                 '["eq","A",["mul","P",["pow",["constant","e"],["mul","r","y"]]]]', '["eq",["sinh","y"],"a"]',
                 '["eq",["sqrt",["add",["pow",["constant","e"],"y"],"a"]],"b"]')


# Lines with odd roots in them (#497): what may be below 0 is asked of each root, by SymPy's facts, as the
# line is built and as its answer is written.
OVER = '["add",["pow","a",2],"a",1]'
ROOTS = ('["mul",["root","a",3],["root","a",6]]', '["mul",["root",%s,3],["root",%s,6]]' % (OVER, OVER),
         '["root",["sqrt","a"],3]', '["mul",["sqrt","a"],["root","a",6],["root",["mul",-1,["pow","b",2]],5]]',
         '["mul",["root",["mul","a","b"],3],["pow",["add","a","b"],["div",2,3]],["root",["sin","a"],9]]')
# Derivatives of which what cancels is looked for among the parts of the line, and what that leaves out is said.
CANCELS = ('["ln",["div",["add","a",1],["add","a","b"]]]', '["atan",["div",["mul","a","b"],["add","a","b"]]]',
           '["div",["add",["sin","a"],"b"],["add",["cos","a"],["exp","a"]]]', '["div",["add","a",-1],["add",["sqrt","a"],-1]]')
# Answers with roots in roots, each written without the outer one.
NESTED = ('["sqrt",["add",5,["mul",2,["sqrt",6]]]]', '["mul","a",["root",["add",7,["mul",-5,["sqrt",2]]],3]]',
          '["sqrt",["add",10,["mul",2,["sqrt",6]],["mul",2,["sqrt",10]],["mul",2,["sqrt",15]]]]')

# Equations in several unknowns: the kinds of number in them, the letters that decide and the unknowns are each
# gone through in one order.
SYSTEMS = (('["eq",["add",["mul","a","x"],["mul","b","y"]],1]', '["eq",["add",["mul","b","x"],["mul","a","y"]],1]'),
           ('["eq",["add",["mul","a","x"],["mul","b","y"]],"c"]', '["eq",["add",["mul","d","x"],["mul","f","y"]],"g"]'),
           ('["eq",["add",["mul",["sqrt",2],"x"],["mul",["root",2,3],"y"]],["ln",6]]',
            '["eq",["add",["mul",["constant","pi"],"x"],["mul",-1,["ln",2],"y"]],["constant","e"]]'),
           ('["eq",["add",["mul",["sin","a"],"x"],["mul",["cos","a"],"y"]],["ln","b"]]',
            '["eq",["add",["mul",["cos","a"],"x"],["div","y","b"]],["sqrt",["add",3,["mul",2,["sqrt",2]]]]]'),
           ('["eq",["add",["mul",["add","a",["pow",["constant","e"],["decimal",-693,3]]],"x"],'
            '["mul",["pow",["constant","e"],["decimal",-231,3]],"y"]],["pow",10,["decimal",301,3]]]',
            '["eq",["add",["mul",["pow",["constant","e"],["decimal",-125,3]],"x"],["mul","b","y"]],3]'),
           ('["eq",["add",["mul",["sum",["div","b",["add","k","a"]],"k",1,2],"x"],"y"],["integral",["div",1,"a"],"a",1,2]]',
            '["eq",["add","x",["mul","a","y"]],["limit",["div",1,"k"],"k","b"]]'),
           # And polynomial ones: their factors, and the roots of each.
           ('["eq",["add",["pow","x",3],"y"],2]', '["eq",["add",["pow","y",3],"x"],1]'),
           ('["eq",["add",["pow","x",2],["pow","y",2]],7]', '["eq",["div",["mul","x","y"],["add","x",1]],["decimal",15,1]]'),
            # With no end of solutions: the order of the families, and of what they ask.
            ('["eq",["mul",["add",["pow","x",2],["mul",-2,["pow","y",2]]],["add",["mul","x","y"],-1]],0]',
             '["eq",["div",["mul",0,"y"],["add","x",3]],0]'))
# An inverse with a letter in it, and an unknown on both sides, with numbers left free.
MATRICES = ('["eq",["mul",["pow",["matrix",["a",["sqrt",2]],[1,"b"]],-1],"X"],["matrix",[["constant","pi"],"a"],["b",1]]]',
            '["eq",["mul",["matrix",["a","b"],[1,2]],"X"],["mul","X",["matrix",["a","b"],[1,2]]]]')


def asked():
    """The requests a reply is held to be one for: every worked example
    and other form of the fixtures, a curve's heights and its marked
    points, those whose reply turned on the order SymPy drew or stand
    beside one that did, solves of solve's own method, linear equations in two unknowns and in a
    matrix, lines with odd roots or a root in a root, and derivatives in which something cancels.
    scripts/one_reply.py asks them in fresh processes."""
    sections = fixture.sections()
    found = [values["request"] for _, values in sections["requests"] + sections["forms"]] + [SAMPLE, POINTS, *TURNED]
    for number in NUMBERS:
        found += [request('["div",%s,["abs",%s]]' % (number, number)), request('["sqrt",["pow",%s,2]]' % number),
                  request('["mul","x",%s]' % number, "integrate", '"x"')]
    found += [request(line, operation) for line in ROOTS for operation in ("simplify", "expand")]
    found += [request(line) for line in NESTED]
    found += [request(line, "differentiate", '"a"') for line in ROOTS + CANCELS]
    found += [request('["system",%s]' % ",".join(rows), "solve", '["list","x","y"]') for rows in SYSTEMS]
    found += [request(equation, "solve", '["matrix-of","X",2,2]') for equation in MATRICES]
    return found + [request(equation, "solve", '"y"') for equation in SOLVES + OF_THE_METHOD]


def fresh(data, seed):
    """The reply to `data` with SymPy's generators seeded with `seed` and
    its caches emptied before it, as another process would have them."""
    sympy.core.cache.clear_cache()
    sympy.core.random.seed(seed)
    return replies.reply(data)


class OrdersTests(unittest.TestCase):
    def test_sympy_asks_its_facts_in_the_one_order(self):
        self.assertIs(FACTS["shuffle"], orders.ordered)
        facts = ["prime", "zero", "extended_positive", "composite", "real", "extended_negative", "algebraic"]
        orders.ordered(facts)
        self.assertEqual(facts, ["algebraic", "real", "zero", "composite", "extended_negative", "extended_positive", "prime"])
        again = ["real", "composite", "extended_negative", "algebraic", "prime", "extended_positive", "zero"]
        orders.ordered(again)
        self.assertEqual(again, facts)
        # SymPy calls it: a stand-in it did not reach would order nothing.
        asked = []

        def recorded(names):
            orders.ordered(names)
            asked.append(list(names))

        sympy.core.cache.clear_cache()
        with patch.entry(FACTS, "shuffle", recorded):
            self.assertIs((sympy.sqrt(2) + sympy.Symbol("orders_x")).is_positive, None)
        self.assertTrue(asked)
        for names in asked:
            self.assertEqual(names, sorted(names, key=orders._place))

    def test_no_fact_of_a_large_whole_number_costs_a_test_for_primes(self):
        # In the order SymPy drew, about half of all processes asked first
        # whether the number is prime: 1.5 s for this one, 68 s for one of
        # 10,000 digits (#316).
        def refused(number):
            raise AssertionError("a test for primes of %d digits" % len(str(number)))

        sympy.core.cache.clear_cache()
        with patch.attribute(sympy.ntheory.primetest, "isprime", refused):
            for number in (sympy.Integer(10**3000 + 7), sympy.Integer(-(10**3000 + 7))):
                for fact in OF_A_WHOLE_NUMBER:
                    with self.subTest(fact=fact, below=number < 0):
                        self.assertIsNotNone(getattr(number, "is_" + fact))

    def test_a_sign_told_from_2_digits_is_asked_after_the_facts_that_cost_less(self):
        # Simplify of log(2^3000000): by name alone SymPy asked first
        # whether numbers with that logarithm in them are below 0, which it
        # tells from 2 digits of each, 67 times at 0.2 s each.
        before = sum(os.times()[:2])
        reply = replies.reply(request('["log",["pow",2,3000000]]'))
        self.assertEqual(reply, b'{"version":6,"forms":[{"expression":["div",["mul",3000000,["ln",2]],["ln",10]],'
                         b'"approximate":false}],"checked":"no"}')
        self.assertLess(sum(os.times()[:2]) - before, 3)

    def test_every_request_starts_the_generator_again_whatever_kind_it_is(self):
        started = []
        form = fixture.sections()["forms"][0][1]["request"]
        with patch.attribute(orders, "fix", lambda: started.append(1)):
            for data in (request('["add","x","x"]'), form, SAMPLE, POINTS, b"not a request"):
                replies.reply(data)
        self.assertEqual(len(started), 5)
        # And it is the generator SymPy draws its points from that starts again.
        sympy.core.random.seed(3)
        replies.reply(request('["add","x","x"]'))
        after = sympy.core.random.rng.random()
        sympy.core.random.seed(orders.SEED)
        self.assertEqual(after, sympy.core.random.rng.random())

    def test_a_solve_for_a_name_in_no_exponent_factors_nothing(self):
        # y² = sin(k·a − c), solved for y: the bridge factored the equation
        # with e^(k·i·a) in it to see whether y stood in an exponent, which
        # took hundredths of a second or did not end by the points SymPy
        # drew, and so by the seed. What looks for that is asked by itself,
        # as solve comes to these roots without it, and it factors nothing.
        shifts = ((6, 1), (15, 4), (7, 2), (9, 5), (11, 3), (13, 6), (16, 1), (17, 4), (18, 2), (19, 5), (20, 3), (14, 6))
        y, a = sympy.symbols("y a")
        with patch.attribute(sympy, "factor", lambda *_, **__: self.fail("factored")):
            for rate, shift in shifts:
                self.assertFalse(reals.may_be_short(sympy.Eq(y**2, sympy.sin(rate * a - shift)), y))
        solves = [request('["eq",["pow","y",2],["sin",["add",["mul",%d,"a"],%d]]]' % (rate, -shift), "solve", '"y"')
                  for rate, shift in shifts]
        for seed in (0, 4):
            with patch.attribute(orders, "SEED", seed):
                before = sum(os.times()[:2])
                for data in solves:
                    self.assertIn(b'"forms":[{"expression":["list",["eq","y",["sqrt",["sin",', replies.reply(data))
                self.assertLess(sum(os.times()[:2]) - before, len(solves))
        # One with the name in an exponent is still factored, to take out what is never 0.
        own, asked = sympy.factor, []
        with patch.attribute(sympy, "factor", lambda value, *more, **options: asked.append(value) or own(value, *more, **options)):
            replies.reply(request('["eq",["mul",["add","x","a"],["exp","x"]],0]', "solve", '"x"'))
        self.assertTrue(asked)

    def test_a_request_has_one_reply_however_sympy_was_seeded_before_it(self):
        for data in asked():
            with self.subTest(data):
                self.assertEqual(len({fresh(data, seed) for seed in range(1, 7)}), 1)
        # In the order SymPy draws, they differ: this test would see a
        # stand-in that SymPy did not reach.
        with patch.entry(FACTS, "shuffle", sympy.core.random._assumptions_shuffle), \
                patch.attribute(orders, "fix", lambda: None):
            drawn = {fresh(TURNED[0], seed) for seed in range(1, 7)}
        sympy.core.cache.clear_cache()
        self.assertGreater(len(drawn), 1)

    def test_a_request_has_one_reply_whatever_was_asked_before_it(self):
        cases = asked()
        sympy.core.cache.clear_cache()
        forward = [replies.reply(data) for data in cases]
        # SymPy's caches now hold what the last of them left.
        backward = [replies.reply(data) for data in reversed(cases)]
        self.assertEqual(forward, backward[::-1])
        self.assertEqual(forward, [fresh(data, 1) for data in cases])

    def test_the_generator_sympy_draws_points_from_starts_the_same_for_each_request(self):
        drawn = []
        for seed in (1, 2):
            sympy.core.random.seed(seed)
            orders.fix()
            drawn.append(sympy.core.random.rng.random())
        self.assertEqual(drawn[0], drawn[1])

    def test_a_name_sympy_makes_is_numbered_from_the_one_number(self):
        self.assertEqual(sympy.Dummy._base_dummy_index, orders.FIRST)
        self.assertGreater(sympy.Dummy("made").dummy_index, orders.FIRST)

    def test_strings_are_hashed_with_the_seed_0(self):
        self.assertEqual(hash("prime"), orders.HASHED)


if __name__ == "__main__":
    unittest.main()
