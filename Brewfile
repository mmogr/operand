# The Homebrew tools the Makefile needs, installed by `make bootstrap`.
# swift-format is not here: it ships in the Xcode toolchain as `swift format`.
brew "swiftlint"
brew "xcodegen"
brew "actionlint"
# actionlint runs shellcheck on every `run:` block when it is installed, so it
# is installed everywhere `make lint` runs, and finds the same problems.
brew "shellcheck"
