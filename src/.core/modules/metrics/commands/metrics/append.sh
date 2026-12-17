# shellcheck shell=bash

DESCRIPTION="Store the events a harness's mod saw in the activity log (the mod calls it)."
DOCS="concepts/guarantees"
HIDDEN=true

hey::use framework.console.args core.harnesses.harness core.modules.metrics.service

usage() {
  cat <<EOF2
Adds the lines on stdin, one JSON object each, to the session's engine.jsonl
in the activity log while metrics.log is on. dotHey's mod sends them; you
never need to run it yourself.

Usage:
  bash hey metrics:append --harness <harness> --session <id>

Options:
  --harness <harness>  The harness the mod runs in, e.g. claude.
  --session <id>       The session the events are from.
  -h, --help           Show this help.

Notes:
  - It fails when the lines can't be stored, so the mod sends them again.
EOF2
}

handle() {
  local harness="" session=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --harness)
        framework.console.args::require_value "$@"
        harness="$2"
        shift
        ;;
      --session)
        framework.console.args::require_value "$@"
        session="$2"
        shift
        ;;
      *) framework.console.args::unexpected "$1" ;;
    esac
    shift
  done
  core.harnesses.harness::exists "$harness" \
    || framework.console.args::invalid "metrics:append needs a harness (got ${harness:-nothing})."
  core.modules.metrics.service::is_on || return 0
  core.modules.metrics.service::record_engine "$harness" "$session" "$(cat)"
}
