# shellcheck shell=bash

# dotHey's guarantees, harness-agnostic: one entry for every harness event a
# harness adapter (harnesses/<id>/hooks.sh) turns into a neutral one. In,
# the GUARANTEE_* fields the adapter fills (GUARANTEE_SESSION, the session's
# id, when the harness gives one); out, GUARANTEE_CONTEXT (for the
# model), GUARANTEE_DENY (a refusal's reason), and GUARANTEE_WARNINGS (for
# the person). See d003.

# The guards on tool calls, in order, each "<file>:<setting>": coreIntegrity
# is a guarantee and can't be switched off; the rest are default guards.
GUARANTEE_GUARDS=(core-integrity:coreIntegrity git-dir:gitDir remote-exec:remoteExec http:http)
GUARANTEE_FIXED_GUARDS=" coreIntegrity "

core.guarantees.dispatch::reset() {
  GUARANTEE_UNREADABLE=false
  GUARANTEE_SETTINGS_FILE=""
  GUARANTEE_SESSION=""
  GUARANTEE_REPLY=""
  GUARANTEE_CONTINUED=false
  GUARANTEE_REPLIES_STYLE=""
  GUARANTEE_PROMPT=""
  GUARANTEE_TOOL=""
  GUARANTEE_COMMAND=""
  GUARANTEE_PATHS=""
  GUARANTEE_URL=""
  GUARANTEE_CONTENT=""
  GUARANTEE_OLD=""
  GUARANTEE_NEW=""
  GUARANTEE_CONTEXT=""
  GUARANTEE_DENY=""
  GUARANTEE_WARNINGS=()
}

# Runs the guarantees of the neutral <event>: session, agent, prompt, tool, or
# stop.
core.guarantees.dispatch::run() {
  case "$1" in
    session | agent)
      hey::use core.guarantees.session
      core.guarantees.session::block "$1"
      ;;
    prompt)
      hey::use core.guarantees.flags core.guarantees.replies
      GUARANTEE_CONTEXT=$(core.guarantees.replies::pending; core.guarantees.flags::directives "$GUARANTEE_PROMPT")
      ;;
    stop)
      hey::use core.guarantees.replies
      core.guarantees.replies::check
      ;;
    tool)
      core.guarantees.dispatch::guard
      if [ -z "$GUARANTEE_DENY" ] && core.guarantees.dispatch::writes; then
        hey::use core.guarantees.session
        core.guarantees.session::first_change
      fi
      ;;
  esac
  # Text that would close the harness's own wrapper around it, defused.
  local open="&lt;system-reminder>" close="&lt;/system-reminder>"
  GUARANTEE_CONTEXT="${GUARANTEE_CONTEXT//<system-reminder>/"$open"}"
  GUARANTEE_CONTEXT="${GUARANTEE_CONTEXT//<\/system-reminder>/"$close"}"
}

# A tool call through every guard that's on, the first refusal winning. A
# call that can't be read is refused: guards fail closed.
core.guarantees.dispatch::guard() {
  local entry file setting
  if $GUARANTEE_UNREADABLE; then
    core.guarantees.dispatch::deny HEY-G-UNREADABLE || true
    return 0
  fi
  for entry in "${GUARANTEE_GUARDS[@]}"; do
    file="${entry%%:*}"
    setting="${entry#*:}"
    if [[ "$GUARANTEE_FIXED_GUARDS" != *" $setting "* ]] && [ "$(hey::setting "guards.$setting" true 2>/dev/null)" = false ]; then
      continue
    fi
    hey::use "core.guarantees.guards.$file"
    "core.guarantees.guards.$file::check" || return 0
  done
}

# <command> without quotes and backslashes, as a shell would mostly read it.
core.guarantees.dispatch::unquoted() {
  printf '%s' "$1" | tr -d "\"'\\\\"
}

# Each path the call names, absolute (relative ones from the project).
core.guarantees.dispatch::paths() {
  local path
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in
      /*) printf '%s\n' "$path" ;;
      *) printf '%s\n' "$BASE/${path#./}" ;;
    esac
  done <<< "$GUARANTEE_PATHS"
}

# The path of this session's <kind> mark in the system's temp directory,
# keyed by the project and the session; fails without a usable session id.
core.guarantees.dispatch::mark() {
  [[ "$GUARANTEE_SESSION" =~ ^[A-Za-z0-9_-]{1,128}$ ]] || return 1
  printf '%s/dothey-%s-%s.%s\n' "${TMPDIR:-/tmp}" "$(printf '%s' "$BASE" | cksum | cut -d ' ' -f 1)" "$GUARANTEE_SESSION" "$1"
}

# Whether the call writes files (rather than reading them).
core.guarantees.dispatch::writes() {
  case "$GUARANTEE_TOOL" in
    Write | Edit | MultiEdit | NotebookEdit) return 0 ;;
  esac
  return 1
}

# Refuses the call with <code>'s line from the codes table.
core.guarantees.dispatch::deny() {
  hey::use core.guarantees.codes
  GUARANTEE_DENY=$(core.guarantees.codes::line "$1")
  return 1
}
