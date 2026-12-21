"""Replaces an attribute or an entry for the length of a `with` block.
unittest.mock imports asyncio, and with it socket, which the interpreter the
app embeds leaves out, so the tests patch with this instead."""

import contextlib

_MISSING = object()


@contextlib.contextmanager
def attribute(owner, name, value):
    old = getattr(owner, name)
    setattr(owner, name, value)
    try:
        yield
    finally:
        setattr(owner, name, old)


@contextlib.contextmanager
def entry(table, key, value):
    old = table.get(key, _MISSING)
    table[key] = value
    try:
        yield
    finally:
        if old is _MISSING:
            del table[key]
        else:
            table[key] = old
