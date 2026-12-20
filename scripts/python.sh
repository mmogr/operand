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

# Every archive the engine trial is built from. install_python.sh fails
# unless python.lock pins each of these.
# shellcheck disable=SC2034
python_known="python sympy mpmath"

# python_url <name> <version>: python.org's iOS XCframework, which sits in a
# folder named for the version without a pre-release suffix, and SymPy's and
# mpmath's wheels on PyPI, by the path PyPI keeps for a wheel's file name.
python_url() {
	case "$1" in
	python) echo "https://www.python.org/ftp/python/${2%%[a-z]*}/python-$2-iOS-XCframework.tar.gz" ;;
	sympy) echo "https://files.pythonhosted.org/packages/py3/s/sympy/sympy-$2-py3-none-any.whl" ;;
	mpmath) echo "https://files.pythonhosted.org/packages/py3/m/mpmath/mpmath-$2-py3-none-any.whl" ;;
	*) return 1 ;;
	esac
}

# python_member <name>: a file the unpacked archive must hold. For the
# interpreter it is the build script the trial's build phase runs.
python_member() {
	case "$1" in
	python) echo Python.xcframework/build/utils.sh ;;
	sympy) echo sympy/__init__.py ;;
	mpmath) echo mpmath/__init__.py ;;
	*) return 1 ;;
	esac
}
