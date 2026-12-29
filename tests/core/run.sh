#!/usr/bin/env bash

# Runs dotHey's core tests with bashunit (lib/bashunit), whose options it
# takes as they are; each harness's tests have a runner of their own, such as
# tests/claudecode/run.sh, and are no part of the full suite:
#
#   bash tests/core/run.sh --run-full-test-suite       every core suite
#   bash tests/core/run.sh --suite unit                one suite (see .bashunitrc), one a run
#   bash tests/core/run.sh tests/core/unit/fs.test.sh  one file
#   bash tests/core/run.sh --filter <name>             the tests whose name matches
#   bash tests/core/run.sh --tag f004                  the tests of a feature
#   bash tests/core/run.sh --tag guards                the tests of an area
#   bash tests/core/run.sh --suite unit --tag guards   those of one suite only
#
# bashunit alone would load the project's .env, secrets included, into every
# test; and what a test leaves behind goes with the folder made here.

set -uo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." || exit 1

# The whole suite takes minutes: it runs only when asked for by name, never as
# what a bare call falls back to, and never mixed with a narrower selection.
FULL_SUITE_OPTION="--run-full-test-suite"
USAGE_STATUS=2

if [ "$#" -eq 0 ]; then
  echo "Please name the tests to run (a file, --filter, --tag, --suite), or $FULL_SUITE_OPTION for every suite." >&2
  exit "$USAGE_STATUS"
fi
for argument in "$@"; do
  [ "$argument" = "$FULL_SUITE_OPTION" ] || continue
  if [ "$#" -ne 1 ]; then
    echo "$FULL_SUITE_OPTION runs every suite, so it takes no other option." >&2
    exit "$USAGE_STATUS"
  fi
  set --
done

# The paths of suite <name> in .bashunitrc, one a line; nothing for a suite it
# doesn't define.
suite_paths() {
  awk -v suite="[suite:$1]" '
    /^\[/ { inside = ($0 == suite); next }
    inside && /^paths *=/ { sub(/^paths *= */, ""); n = split($0, paths, /[ ,]+/); for (i = 1; i <= n; i++) if (paths[i] != "") print paths[i] }
  ' .bashunitrc
}

# One suite a run, given as its paths: bashunit itself drops --suite as soon as
# any option takes a value (--filter, --tag), reading that value as a path.
arguments=()
suite=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --suite)
      [ -z "$suite" ] || { echo "A run takes one suite; run each suite on its own." >&2; exit "$USAGE_STATUS"; }
      suite="${2-}"
      paths=$(suite_paths "$suite")
      [ -n "$suite" ] && [ -n "$paths" ] || { echo "There's no suite ${suite:-to run}: see .bashunitrc." >&2; exit "$USAGE_STATUS"; }
      while IFS= read -r path; do arguments+=("$path"); done <<< "$paths"
      shift 2
      ;;
    *)
      arguments+=("$1")
      shift
      ;;
  esac
done
set -- ${arguments[@]+"${arguments[@]}"}

# Agents, CI, and colors change dotHey's output: a test asks for them itself.
unset AI_AGENT CI DOTHEY FORCE_COLOR CLICOLOR_FORCE CDPATH
# A session's own variables lead to its project, which no test may reach.
for variable in "${!CLAUDE@}" "${!HEY_@}"; do unset "$variable"; done
# A git hook, for one, sets GIT_DIR, which git obeys over the folder it's in;
# and no test's git reaches another machine.
for variable in "${!GIT_@}"; do unset "$variable"; done
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file

command -v jq >/dev/null || { echo "The tests need jq, to check dotHey's JSON with something other than dotHey." >&2; exit 1; }

TESTS_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dothey-tests"
TESTS_RUN_DIR=$(mktemp -d) && TESTS_RUN_DIR=$(cd -P -- "$TESTS_RUN_DIR" && pwd) || exit 1
trap 'rm -rf -- "$TESTS_RUN_DIR"' EXIT
export TESTS_CACHE_DIR TESTS_RUN_DIR TMPDIR="$TESTS_RUN_DIR"

# The tests run from a copy, so this project's files, settings and links
# included, are out of their reach; and an edit made while they run can't make
# a test compare two versions. A report's path is to be absolute.
TESTS_COPY="$TESTS_RUN_DIR/repository"
mkdir -p "$TESTS_COPY/tests" \
  && cp -a src lib install.sh .bashunitrc "$TESTS_COPY/" \
  && cp -a tests/core "$TESTS_COPY/tests/" \
  && cd "$TESTS_COPY" || exit 1

export BASHUNIT_SKIP_ENV_FILE=true
export BASHUNIT_BOOTSTRAP=tests/core/bootstrap.sh
export BASHUNIT_DEFAULT_PATH=tests/core
export BASHUNIT_RERUN_CACHE_DIR="$TESTS_CACHE_DIR"
# A test that asserts nothing proves nothing.
export BASHUNIT_FAIL_ON_RISKY=true
# Parallel jobs through bashunit's variables, not --jobs auto: bashunit reads
# that "auto" as a test path, and a path makes it drop every --suite given.
export BASHUNIT_PARALLEL_RUN=true
CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)
# bashunit runs this many files at once and, in each, this many tests: squared,
# it's to reach two tests a core, as some wait for what another builds (once).
TESTS_PER_CORE=2
BASHUNIT_PARALLEL_JOBS=1
while [ $((BASHUNIT_PARALLEL_JOBS * BASHUNIT_PARALLEL_JOBS)) -lt $((CORES * TESTS_PER_CORE)) ]; do
  BASHUNIT_PARALLEL_JOBS=$((BASHUNIT_PARALLEL_JOBS + 1))
done
export BASHUNIT_PARALLEL_JOBS

bash lib/bashunit --simple "$@"
