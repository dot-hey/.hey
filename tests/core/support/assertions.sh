# shellcheck shell=bash

# Assertions about dotHey's runs and projects, beside bashunit's own. As there,
# what's expected comes first.

# The last run succeeded.
assert_succeeded() {
  if [ "$STATUS" -eq 0 ]; then
    bashunit::assertion_passed
  else
    bashunit::assertion_failed "status 0${1:+ ($1)}" "status $STATUS: $ERRORS"
  fi
}

# The last run ended with exactly <status>.
assert_status() {
  if [ "$STATUS" -eq "$1" ]; then
    bashunit::assertion_passed
  else
    bashunit::assertion_failed "status $1${2:+ ($2)}" "status $STATUS: $OUTPUT$ERRORS"
  fi
}

# The link at <path> leads to <target>, wherever it's read from.
assert_links_to() {
  local target="$1" path="$2" directory
  if [ ! -L "$path" ]; then
    bashunit::assertion_failed "a link to $target" "no link at $path"
    return
  fi
  directory=$(cd -P -- "$(dirname -- "$path")" && cd -P -- "$(dirname -- "$(readlink "$path")")" 2>/dev/null && pwd)
  assert_same "$target" "$directory/$(basename -- "$(readlink "$path")")"
}

# <path> is dotHey's entry for the dotHey in <dir>, from the project's root:
# a script of its own, no link, that runs <dir>'s hey.
assert_entry_runs() {
  local dir="$1" path="$2"
  if [ -L "$path" ] || [ ! -f "$path" ]; then
    bashunit::assertion_failed "dotHey's entry script at $path" "$(ls -ld "$path" 2>&1)"
    return
  fi
  assert_holds "'$dir/.core/system/bin/hey'" "$path"
}

# Nothing is at <path>, not even a broken link.
assert_absent() {
  if [ ! -e "$1" ] && [ ! -L "$1" ]; then
    bashunit::assertion_passed
  else
    bashunit::assertion_failed "nothing at $1" "$(ls -ld "$1")"
  fi
}

# <path> is a real file or folder, not a link.
assert_real() {
  if [ -e "$1" ] && [ ! -L "$1" ]; then
    bashunit::assertion_passed
  else
    bashunit::assertion_failed "a real file or folder at $1" "$(ls -ld "$1" 2>&1)"
  fi
}

# <file> holds <text>.
assert_holds() {
  assert_contains "$1" "$(cat "$2")"
}

assert_lacks() {
  assert_not_contains "$1" "$(cat "$2")"
}

# <file> is as <copy> is.
assert_unchanged() {
  assert_same "$(cat "$1")" "$(cat "$2")"
}
