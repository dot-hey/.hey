#!/usr/bin/env bash

# Lints dotHey's scripts and its tests, before the tests and apart from them:
#
#   bash tests/core/lint.sh
#
# Only the scripts whose content changed since they last passed are read again.

set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/../.."

# Off for every file: SC1090 and SC1091, as hey::use loads modules by name,
# not by a path shellcheck could follow; SC2034, as globals are set in one
# module and read in another; SC2015 and SC2016, the A && B || C and
# literal-'$' idioms dotHey writes on purpose. Everything else, notes
# included, fails.
LINT_EXCLUSIONS="SC1090,SC1091,SC2034,SC2015,SC2016"
# What the tests do on purpose besides: a variable changed for one run only.
LINT_TEST_EXCLUSIONS="$LINT_EXCLUSIONS,SC2030,SC2031"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dothey-tests"
EVENTS="src/.core/events.json"
EVENTS_COPY="tests/claudecode/events.fixture.js"

command -v shellcheck >/dev/null || { echo "Linting needs shellcheck." >&2; exit 1; }
mkdir -p "$CACHE_DIR"
failed=0

# Shellchecks the scripts under <paths> that changed: each one's checksum is
# kept in the cache <name>, with the rules it passed.
lint() {
  local passed="$CACHE_DIR/lint-$1" exclusions="$2" sums changed
  shift 2
  touch "$passed"
  sums=$(find "$@" -type f \( -name '*.sh' -o -path '*/bin/*' \) -exec cksum {} + | sed "s/$/ $exclusions/")
  changed=$(grep -vxF -f "$passed" <<< "$sums" | sed "s/^[0-9]* [0-9]* //; s/ $exclusions\$//" || true)
  if [ -n "$changed" ]; then
    tr '\n' '\0' <<< "$changed" | xargs -0 -n 8 -P 2 shellcheck -x -s bash -S info -e "$exclusions" || { failed=1; return; }
  fi
  printf '%s\n' "$sums" > "$passed"
}

lint source "$LINT_EXCLUSIONS" src install.sh
lint tests "$LINT_TEST_EXCLUSIONS" tests/core

# The mod's tests can't read outside the mod, so they have a copy.
if [ "export default $(cat "$EVENTS")" != "$(cat "$EVENTS_COPY")" ]; then
  echo "$EVENTS_COPY is no longer $EVENTS as a module." >&2
  failed=1
fi

exit "$failed"
