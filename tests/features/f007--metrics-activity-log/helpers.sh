# shellcheck shell=bash
# Shared by f007's tests: events sent to the activity log as Claude Code's
# background hooks send them.

. "$(dirname -- "${BASH_SOURCE[0]}")/../f004--guarantees-dispatcher/helpers.sh"

SESSION="5f0c2a7e-1b1d-4c55-9a55-0d8f6f1f2a11"

# The settings with the log on, plus the metrics <members> given.
log_on() {
  sandbox::settings "\"metrics\": {\"log\": true${1:+, $1}}"
}

# Sends <json> as <event>'s input to the log.
record() {
  printf '%s' "$2" > "$SANDBOX/.hook-input"
  run bash -c "bash ./hey metrics:record $1 --harness claude < .hook-input"
}

# An event's input for the tests' session, with more <members>.
input() {
  printf '{"session_id":"%s"%s}' "$SESSION" "${1:+,$1}"
}

# The folder of the tests' session in the log at <path> (.core/metrics).
session_log() {
  printf '%s/claude/%s\n' "${1:-$DOTHEY/.core/metrics}" "$SESSION"
}

# The recording hooks registered for <event>.
recorders() {
  json_value "$(cat "$SANDBOX/$SETTINGS")" ".hooks.$1[].hooks[].command" | grep -F 'metrics:record' || true
}

# The permissions of <path>, as ls prints them.
mode_of() {
  # shellcheck disable=SC2012
  ls -ld "$1" | cut -c 1-10
}
