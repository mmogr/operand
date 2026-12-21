#!/bin/sh
# What the engine scripts know about each archive python.lock pins: where it
# is downloaded from and a file it must hold. Sourced by install_python.sh
# and pin_python.sh; the download, the unpacking, and the reading and writing
# of a lock are scripts/tools.sh's, as for tools.lock.

# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
# The scripts that source this read these.
# shellcheck disable=SC2034
python_lock="$tools_root/python.lock"

# Every archive the engine trial is built from, then the development tools
# `make engine-sympy-tests` runs SymPy's own tests with: pytest and the
# packages it imports, and hypothesis and its one. scripts/embed_python.sh
# copies only SymPy and mpmath into a build, so the tools are never built
# into an app. install_python.sh fails unless python.lock pins each of these.
# shellcheck disable=SC2034
python_known="python sympy mpmath pytest pluggy iniconfig packaging pygments hypothesis sortedcontainers"

# python_url <name> <version>: python.org's iOS XCframework, which sits in a
# folder named for the version without a pre-release suffix, and SymPy's and
# mpmath's wheels on PyPI, by the path PyPI keeps for a wheel's file name.
python_url() {
	case "$1" in
	python) echo "https://www.python.org/ftp/python/${2%%[a-z]*}/python-$2-iOS-XCframework.tar.gz" ;;
	sympy | mpmath | pytest | pluggy | iniconfig | packaging | pygments | hypothesis)
		echo "https://files.pythonhosted.org/packages/py3/$(echo "$1" | cut -c1)/$1/$1-$2-py3-none-any.whl" ;;
	sortedcontainers)
		echo "https://files.pythonhosted.org/packages/py2.py3/s/$1/$1-$2-py2.py3-none-any.whl" ;;
	*) return 1 ;;
	esac
}

# python_member <name>: a file the unpacked archive must hold. For the
# interpreter it is the build script the trial's build phase runs.
python_member() {
	case "$1" in
	python) echo Python.xcframework/build/utils.sh ;;
	sympy | mpmath | pytest | pluggy | iniconfig | packaging | pygments | hypothesis | sortedcontainers)
		echo "$1/__init__.py" ;;
	*) return 1 ;;
	esac
}
