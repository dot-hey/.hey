#!/usr/bin/env bash

# Runs the Claude Code mod's tests, a suite of its own, apart from the core's
# (tests/core/run.sh) and never part of its full suite:
#
#   bash tests/claudecode/run.sh
#
# The mod (src/.core/harnesses/claude/plugin/) holds only what Claude Code
# loads, as it is linked into the project's .claude/skills/. `claude plugin
# test` runs the tests inside the mod's own folder and refuses a link that
# leads out of it, so the mod and these tests are copied together into a
# temporary folder for the run; the tests' imports (../hooks/...) find the mod
# there as they would beside it.

set -euo pipefail

TESTS_DIR=$(CDPATH='' cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPOSITORY_DIR=$(dirname -- "$(dirname -- "$TESTS_DIR")")
MOD_DIR="$REPOSITORY_DIR/src/.core/harnesses/claude/plugin"

command -v claude >/dev/null || { echo "The mod's tests need Claude Code's claude command." >&2; exit 1; }

workspace=$(mktemp -d)
trap 'rm -rf -- "$workspace"' EXIT
cp -a "$MOD_DIR/." "$workspace/"
mkdir "$workspace/tests"
cp -a "$TESTS_DIR/." "$workspace/tests/"
rm -f -- "$workspace/tests/run.sh"
# From there, so claude never opens this project or writes its settings.
cd "$workspace"
claude plugin test "$workspace"
