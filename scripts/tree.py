"""The files of the tree the source checks read: those git lists, tracked or
untracked and not ignored, that exist, as paths relative to the root. A file
.gitignore ignores, such as anything under .build, is not listed. git that
cannot run, or cannot list the tree, ends the check with a message."""

import os
import subprocess
import sys


def files(root, check):
    """The files under <root>, sorted. <check> names the check in the message
    when git cannot list them."""
    try:
        listed = subprocess.run(["git", "-C", root, "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True).stdout
    except (OSError, subprocess.CalledProcessError) as error:
        sys.exit("%s: git cannot list the files of %s: %s" % (check, root, error))
    paths = {p for p in listed.decode("utf-8", "replace").split("\0") if p}
    return sorted(p for p in paths if os.path.isfile(os.path.join(root, p)))
