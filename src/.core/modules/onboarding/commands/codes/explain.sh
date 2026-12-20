# shellcheck shell=bash

DESCRIPTION="Explain one of dotHey's HEY-* codes and its next step."
HIDDEN=true
FOR_AGENTS=true
JSON=true

hey::use framework.console.output framework.helpers.json core.guarantees.codes

usage() {
  cat <<EOF2
Prints what <code> means and the next step: the codes dotHey's session
context, its guards, and its commands name. For agents; not listed.

Usage:
  bash hey codes:explain <code> [--json]

Arguments:
  <code>       A code such as HEY-SETUP or HEY-G-GITDIR.

Options:
  --json       Print {"code", "meaning", "next"}.
  -h, --help   Show this help.
EOF2
}

handle() {
  local code="${1-}" row
  [ $# -eq 1 ] || framework.console.output::fail_as "$EXIT_USAGE" "codes:explain needs one code, such as HEY-SETUP."
  row=$(core.guarantees.codes::row "$code") || framework.console.output::fail_as "$EXIT_NOT_FOUND" "There's no dotHey code $code."
  if $HEY_JSON; then
    printf '{"code":%s,"meaning":%s,"next":%s}\n' "$(framework.helpers.json::string "$code")" \
      "$(framework.helpers.json::string "${row%%$'\t'*}")" "$(framework.helpers.json::string "${row#*$'\t'}")"
  else
    printf '%s: %s\nNext: %s\n' "$code" "${row%%$'\t'*}" "${row#*$'\t'}"
  fi
}
