# shellcheck shell=bash

# Work shared by a whole run: built by the first test that needs it, waited
# for by the others, and thrown away with the run.

ONCE=""

# Builds <key> with <builder> (given the folder to fill) unless this run did
# already; its folder in ONCE. A builder that fails, fails every test that
# needs what it builds.
once() {
  local key="$1" builder="$2" place="$TESTS_RUN_DIR/once/$1"
  ONCE="$place/result"
  [ ! -e "$place/ready" ] || return 0
  mkdir -p "$TESTS_RUN_DIR/once"
  if mkdir "$place" 2>/dev/null; then
    mkdir "$ONCE"
    if ("$builder" "$ONCE") > "$place/log" 2>&1; then : > "$place/ready"; else : > "$place/failed"; fi
  fi
  until [ -e "$place/ready" ] || [ -e "$place/failed" ]; do
    command sleep 0.05
  done
  if [ -e "$place/failed" ]; then
    bashunit::fail "could not build $key: $(cat "$place/log")"
    exit 1
  fi
}
