"""What the trial cancels beside a request of its own: one that never ends,
and two that each spend seconds inside a single call of C, where no
bytecode runs. Those two do end, because nothing may be able to stop them.
"""

import itertools


def endless():
    count = 0
    while True:
        count += 1


def power():
    """A whole number of 25 million bits."""
    return "" if 3**16_000_000 else None


def c_loop():
    """A call that looks for no signal as it runs, as arithmetic on large
    whole numbers does."""
    return "" if sum(itertools.repeat(0, 1_500_000_000)) == 0 else None
