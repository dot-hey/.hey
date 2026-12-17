# shellcheck shell=bash

DESCRIPTION="Store one harness event in the activity log (the harness's hooks call it)."
DOCS="concepts/guarantees"
HIDDEN=true

hey::use framework.console.args core.harnesses.harness core.modules.metrics.service

usage() {
  cat <<EOF2
Stores <event> in the activity log while metrics.log is on: its input, read
on stdin, as <harness> sent it, and at the end of a turn the transcripts too.
Link registers it in the harness's settings; you never need to run it
yourself.

Usage:
  bash hey metrics:record <event> --harness <harness>

Arguments:
  <event>              The harness's event name, e.g. PostToolUse.

Options:
  --harness <harness>  The harness sending the event, e.g. claude.
  -h, --help           Show this help.

Notes:
  - Nothing is filtered: the log holds whatever the session did.
  - It prints nothing on stdout and exits 0 even when it can't store the
    event, so a harness never reads it as an answer.
EOF2
}

handle() {
  local event="" harness=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --harness)
        framework.console.args::require_value "$@"
        harness="$2"
        shift
        ;;
      -*) framework.console.args::unexpected "$1" ;;
      *)
        [ -z "$event" ] || framework.console.args::unexpected "$1"
        event="$1"
        ;;
    esac
    shift
  done
  [[ "$event" =~ ^[A-Za-z]+$ ]] || framework.console.args::invalid "metrics:record needs the event's name (got ${event:-nothing})."
  core.harnesses.harness::exists "$harness" && [ -n "$(core.harnesses.harness::data "$harness" .hooks.record.command)" ] \
    || framework.console.args::invalid "metrics:record needs a harness whose activity can be recorded (got ${harness:-nothing})."
  core.modules.metrics.service::is_on || return 0
  core.modules.metrics.service::record "$harness" "$event" "$(cat)" || hey::flush_errors
  return 0
}
