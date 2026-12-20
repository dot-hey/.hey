# shellcheck shell=bash

DESCRIPTION="Run dotHey's guarantees for one harness event (the harness's hooks call it)."
DOCS="concepts/guarantees"
HIDDEN=true

hey::use framework.console.args

usage() {
  cat <<EOF2
Runs dotHey's guarantees for <event>: reads the event as <harness> sends it on
stdin, and answers in that harness's format on stdout. Setup registers it in
the harness's settings; you never need to run it yourself.

Usage:
  bash hey hooks:run <event> --harness <harness> [--part <n>]

Arguments:
  <event>              The harness's event name, e.g. SessionStart.

Options:
  --harness <harness>  The harness sending the event, e.g. claude.
  --part <n>           Which part of a long answer to give, for a harness that
                       caps each hook's answer (default: 1).
  -h, --help           Show this help.

Notes:
  - It always exits 0, so a harness never reads a failure as a refusal; a
    refusal is part of its answer.
EOF2
}

handle() {
  local event="" harness="" part=1
  while [ $# -gt 0 ]; do
    case "$1" in
      --harness)
        framework.console.args::require_value "$@"
        harness="$2"
        shift
        ;;
      --part)
        framework.console.args::require_value "$@"
        [[ "$2" =~ ^[1-9][0-9]*$ ]] || framework.console.args::invalid "--part needs a number from 1 (got $2)."
        part="$2"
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
  [[ "$event" =~ ^[A-Za-z]+$ ]] || framework.console.args::invalid "hooks:run needs the event's name (got ${event:-nothing})."
  HARNESS_ONLY="$harness"
  hey::use core.harnesses.harness
  core.harnesses.harness::exists "$harness" && [ -f "$CORE_DIR/harnesses/$harness/hooks.sh" ] \
    || framework.console.args::invalid "hooks:run needs a harness with hooks (got ${harness:-nothing})."
  hey::use "core.harnesses.$harness.hooks"
  "core.harnesses.$harness.hooks::run" "$event" "$(cat)" "$part"
  return 0
}
