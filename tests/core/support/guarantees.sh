# shellcheck shell=bash

# dotHey's guarantees called in its runtime, without a harness in between:
# GUARANTEE_* in, GUARANTEE_* out. Each call starts anew, as a hook does.

GUARANTEE_CALL_CODE='hey::use core.guarantees.dispatch
  guard_command() { (core.guarantees.dispatch::reset; GUARANTEE_TOOL=Bash GUARANTEE_COMMAND="$1"; core.guarantees.dispatch::guard; printf "%s\n" "${GUARANTEE_DENY%%:*}"); }
  guarantee() { core.guarantees.dispatch::reset; eval "${2-}"; core.guarantees.dispatch::run "$1"; }
  answer() { printf "%s" "$GUARANTEE_CONTEXT"; [ ${#GUARANTEE_WARNINGS[@]} -eq 0 ] || printf "%s\n" "${GUARANTEE_WARNINGS[@]}" >&2; }'

# Runs <code> with guard_command <command>, guarantee <event> [<fields to
# set>], and answer at hand.
guarantees() {
  local code="$1"
  shift
  core "$GUARANTEE_CALL_CODE
    $code" "$@"
}

# Every shell command given is refused with exactly <code>; "" lets it through.
assert_guarded() {
  local code="$1" command index=0
  shift
  guarantees 'for command in "$@"; do guard_command "$command"; done; echo end' "$@"
  for command in "$@"; do
    index=$((index + 1))
    assert_same "[$code]" "[$(sed -n "${index}p" <<< "$OUTPUT")]" "$command"
  done
  assert_same end "$(sed -n "$((index + 1))p" <<< "$OUTPUT")"
}

assert_lets_through() {
  assert_guarded "" "$@"
}

# The settings of a project whose setup and context are done.
ready_settings() {
  edit_settings '.state.setup = {harnesses: ["claude"], pending: [], done: ["context"]} | .state.isReady = true | .project = {name: "Acme", description: "A shop for things."}'
}
