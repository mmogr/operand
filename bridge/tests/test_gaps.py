"""An equation true wherever it has a value names the numbers at which, as
typed, it has none, every one of them and no other, or says it cannot be
solved."""

import unittest

import sympy

from bridge import coding, gaps, roots
from bridge.tests import patch, replies
from bridge.tests.test_coding import request


def solve(equation):
    return replies.reply(request(equation, "solve", '"x"'))


def every_number_except(*gaps):
    items = ['["eq","x",%s]' % gap for gap in gaps]
    listed = items[0] if len(items) == 1 else '["list",%s]' % ",".join(items)
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"symbolically",'
            '"remarks":["every-number-except"]}' % listed).encode("utf-8")


def itself(side):
    """An equation of `side` with itself."""
    return '["eq",%s,%s]' % (side, side)


class GapsTests(unittest.TestCase):
    def held(self, cases):
        for equation, reply in cases:
            with self.subTest(equation):
                self.assertEqual(solve(equation), reply)

    def test_each_number_with_no_value_is_named_least_first_and_once(self):
        less_one = '["add",["pow","x",2],-1]'
        two = '["add",["div","x","x"],["div",["mul",2,"x",["add","x",-1]],["mul",2,"x",["add","x",-1]]]]'
        self.held([
            ('["eq",["div","x","x"],1]', every_number_except("0")),
            ('["eq",["div",%s,%s],1]' % (less_one, less_one), every_number_except("-1", "1")),
            ('["eq",["div",%s,["add","x",-1]],["add","x",1]]' % less_one, every_number_except("1")),
            ('["eq",%s,2]' % two, every_number_except("0", "1")),
            ('["eq",["div",1,["div",1,"x"]],"x"]', every_number_except("0")),
            ('["eq",["mul",0,["div",1,"x"]],0]', every_number_except("0")),
            (itself('["div",1,["add",["pow","x",2],1]]'),
             every_number_except('["mul",-1,["constant","i"]]', '["constant","i"]')),
            (itself('["div",1,["add","x","a"]]'), every_number_except('["mul",-1,"a"]')),
            (itself('["ln","x"]'), every_number_except("0")),
            (itself('["div",1,["ln","x"]]'), every_number_except("0", "1")),
            (itself('["sin",["div",1,"x"]]'), every_number_except("0")),
            (itself('["atan","x"]'), every_number_except('["mul",-1,["constant","i"]]', '["constant","i"]')),
            (itself('["atanh","x"]'), every_number_except("-1", "1")),
        ])

    def test_a_power_of_0_has_a_value_only_when_its_exponent_is_0_or_above(self):
        self.held([
            (itself('["pow","x","x"]'), coding.failure("every-number")),
            (itself('["pow","x",["add","x",-1]]'), every_number_except("0")),
            (itself('["pow","x",["add",2,["constant","i"]]]'), coding.failure("every-number")),
            (itself('["pow","x",["constant","i"]]'), every_number_except("0")),
            (itself('["pow","x",["add",-1,["constant","i"]]]'), every_number_except("0")),
            (itself('["sqrt","x"]'), coding.failure("every-number")),
            (itself('["pow","x",["div",-1,3]]'), every_number_except("0")),
            (itself('["pow","x","a"]'), coding.failure("cannot-solve")),
        ])

    def test_one_with_a_value_at_every_number_still_says_so(self):
        self.held([
            (itself('"x"'), coding.failure("every-number")),
            (itself('["asin","x"]'), coding.failure("every-number")),
            (itself('["erf","x"]'), coding.failure("every-number")),
            (itself('["div",1,["pow",["constant","e"],"x"]]'), coding.failure("every-number")),
            ('["eq",["integral","x","x"],["div",["pow","x",2],2]]', coding.failure("every-number")),
            ('["eq",["derivative",["pow","x",2],"x"],["mul",2,"x"]]', coding.failure("every-number")),
        ])

    def test_one_whose_gaps_are_not_all_known_cannot_be_solved(self):
        self.held([(equation, coding.failure("cannot-solve")) for equation in (
            itself('["tan","x"]'), itself('["div",1,["sin","x"]]'), itself('["gamma","x"]'),
            # SymPy lists the zeros of (3/2)ˣ − 1 short.
            itself('["div",1,["add",["pow",["div",3,2],"x"],-1]]'),
            itself('["div",1,["add",["pow","x",3],["mul",-3,"x"],1]]'),
            itself('["integral",["div",1,"t"],"t",1,"x"]'), itself('["derivative",["abs","x"],"x"]'))])

    def test_a_name_that_is_a_factor_of_what_is_divided_by_is_not_to_be_0(self):
        self.held([('["eq",["div",["mul","a","x"],["mul","a","x"]],1]',
                    every_number_except("0")[:-1] + b',"only-where":[["ne","a",0]]}')])

    def test_the_roots_of_a_cubic_or_a_quartic_with_i_in_it_are_not_asked_for(self):
        def refused(*_):
            raise AssertionError("SymPy is asked for roots that take it more than 15 s")
        x = sympy.Symbol("x")
        with patch.attribute(sympy, "solveset", refused):
            self.held([(itself('["atan",%s]' % inside), coding.failure("cannot-solve")) for inside in (
                '["add",["pow","x",4],"x"]', '["add",["pow","x",3],"x",1]', '["add",["pow","x",3],["mul",-3,"x"]]')])
        for value, count in ((x ** 4 + sympy.I, 4), (x ** 4 + sympy.I * x ** 2 + 1, 4), ((x + 1) ** 4 - sympy.I, 4), (x ** 3 - sympy.I * x, 3)):
            with self.subTest(value):
                found = gaps._zeros(value, x, [])
                self.assertEqual((len(found), all(map(roots.exact, found))), (count, True))


if __name__ == "__main__":
    unittest.main()
