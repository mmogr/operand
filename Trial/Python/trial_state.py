"""Puts SymPy and mpmath back as they were before a request that was stopped.

Both keep state in their modules for the life of the process: tables filled
when first needed, marks on work in hand, caches. A request stopped partway
can leave any of it half done, and what is half done then looks done. So the
state is recorded while nothing is running, and after a stopped request all
of it that differs is put back, whatever it is for.

The state is every dictionary, list, set, deque, array, class attribute,
closure variable and object's attribute that can be reached from a module of
either without leaving code of theirs. A module first loaded since the record
is dropped, to be loaded afresh. What C code keeps is not seen, nor is state
of the standard library; the functools caches are, and are emptied.
"""

import functools
import json
import sys
import time
import types
import weakref
from array import array
from collections import OrderedDict, deque
from operator import is_

CACHE = type(functools.lru_cache(len))
ATOMS = (int, float, complex, str, bytes, bool, type(None))
WEAK = (weakref.WeakKeyDictionary, weakref.WeakValueDictionary)
# Numbers given out once each; taking them back would give one out twice.
COUNTERS = ("_count",)
ABSENT = object()


def ours(name):
    return isinstance(name, str) and name.partition(".")[0] in ("sympy", "mpmath")


def loaded():
    return {name for name in sys.modules if ours(name)}


def read(getter, *arguments):
    try:
        return getter(*arguments)
    except (AttributeError, ValueError):
        return ABSENT


def cell_value(cell):
    return cell.cell_contents


def same(now, then):
    return len(now) == len(then) and all(map(is_, now, then))


class State:
    """A record of the state, made by walking it."""

    def __init__(self):
        self.modules = loaded()
        self.dicts, self.classes, self.lists, self.arrays, self.sets = [], [], [], [], []
        self.cells, self.slots, self.caches = [], [], []
        self.slots_of = {}
        seen = set()
        self.todo = [sys.modules[name] for name in self.modules]
        while self.todo:
            item = self.todo.pop()
            if type(item) not in ATOMS and id(item) not in seen:
                seen.add(id(item))
                self.visit(item, type(item))

    def visit(self, item, kind):
        if isinstance(item, types.ModuleType):
            if ours(item.__name__):
                self.add_dict(vars(item))
        elif isinstance(item, type):
            if ours(item.__module__):
                self.add_class(item)
        elif kind is types.FunctionType:
            if ours(item.__module__) or item.__module__ == "functools":
                self.add_function(item)
        elif kind is CACHE:
            self.caches.append(item)
            self.todo.append(item.__wrapped__)
        elif kind in (staticmethod, classmethod):
            self.todo.append(item.__func__)
        elif kind is property:
            self.todo += (item.fget, item.fset, item.fdel)
        elif kind is types.MethodType:
            self.todo += (item.__self__, item.__func__)
        elif isinstance(item, functools.partial):
            self.todo += (item.func, item.args, item.keywords)
        else:
            self.add_contents(item)
            if ours(kind.__module__) or kind in WEAK:
                self.add_attributes(item, kind)

    def add_contents(self, item):
        if isinstance(item, dict):
            self.add_dict(item)
        elif isinstance(item, (list, deque)):
            self.lists.append((item, tuple(item)))
            self.todo += item
        elif isinstance(item, array):
            self.arrays.append((item, item[:]))
        elif isinstance(item, set):
            self.sets.append((item, frozenset(item)))
            self.todo += item
        elif isinstance(item, (tuple, frozenset)):
            self.todo += item

    def add_dict(self, item):
        keys, values = tuple(dict.keys(item)), tuple(dict.values(item))
        self.dicts.append((item, keys, values))
        self.todo += keys
        self.todo += values

    def add_class(self, item):
        # Python keeps its own notes on a class under names like __doc__.
        attributes = {name: value for name, value in vars(item).items()
                      if name not in COUNTERS and not name.startswith("__")}
        self.classes.append((item, attributes))
        self.todo += vars(item).values()
        self.todo += item.__mro__
        self.todo.append(type(item))

    def add_function(self, item):
        for cell in item.__closure__ or ():
            value = read(cell_value, cell)
            self.cells.append((cell, value))
            self.todo.append(value)
        self.todo += item.__defaults__ or ()
        self.todo.append(item.__kwdefaults__)
        self.add_dict(item.__dict__)

    def add_attributes(self, item, kind):
        if kind not in self.slots_of:
            self.slots_of[kind] = [member for base in kind.__mro__ for member in vars(base).values()
                                   if type(member) is types.MemberDescriptorType]
            self.todo.append(kind)
        for member in self.slots_of[kind]:
            value = read(member.__get__, item)
            self.slots.append((item, member, value))
            self.todo.append(value)
        attributes = read(object.__getattribute__, item, "__dict__")
        if attributes is not ABSENT:
            self.add_dict(attributes)

    def restore(self):
        for cache in self.caches:
            cache.cache_clear()
        for item, keys, values in self.dicts:
            if not (same(dict.values(item), values) and same(dict.keys(item), keys)):
                kind = OrderedDict if isinstance(item, OrderedDict) else dict
                kind.clear(item)
                kind.update(item, zip(keys, values))
        for item, then in self.classes:
            now = {name: value for name, value in vars(item).items()
                   if name not in COUNTERS and not name.startswith("__")}
            if not (same(now.values(), then.values()) and now.keys() == then.keys()):
                for name in now.keys() - then.keys():
                    type.__delattr__(item, name)
                for name, value in then.items():
                    if now.get(name, ABSENT) is not value:
                        type.__setattr__(item, name, value)
        for item, then in self.lists:
            if not same(item, then):
                item.clear()
                item.extend(then)
        for item, then in self.arrays:
            if item != then:
                item[:] = then
        for item, then in self.sets:
            if item != then:
                item.clear()
                item.update(then)
        for cell, then in self.cells:
            if read(cell_value, cell) is not then:
                if then is ABSENT:
                    del cell.cell_contents
                else:
                    cell.cell_contents = then
        for item, member, then in self.slots:
            if read(member.__get__, item) is not then:
                if then is ABSENT:
                    member.__delete__(item)
                else:
                    member.__set__(item, then)
        for name in loaded() - self.modules:
            del sys.modules[name]


STATE = None
TIMES = []


def record():
    """Records the state. The first time is as the engine becomes ready."""
    global STATE
    start = time.perf_counter()
    STATE = State()
    TIMES.append(time.perf_counter() - start)
    return ""


def recording():
    """How long recording the state took as the engine became ready, and how
    many times and how long at most it was recorded again."""
    return json.dumps({"recordedFirst": TIMES[0], "recordedAgain": len(TIMES) - 1,
                       "recordedAgainLongest": max(TIMES[1:], default=0)})


def finished(whole):
    """Called after each request that could have been stopped, before the
    next. One that did not run to its end, whether it was stopped or it
    failed, is undone. One that did leaves the state sound; if it loaded
    modules the state is recorded again, so that undoing a later request does
    not drop them."""
    if not whole:
        STATE.restore()
    elif loaded() != STATE.modules:
        record()
    return ""
