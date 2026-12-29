# shellcheck shell=bash

# dotHey's guarantees, harness-agnostic: one entry for every harness event a
# harness adapter (harnesses/<id>/hooks.sh) turns into a neutral one. In,
# the GUARANTEE_* fields the adapter fills (GUARANTEE_SESSION, the session's
# id, when the harness gives one; GUARANTEE_HARNESS, the harness's id); out, GUARANTEE_CONTEXT (for the
# model), GUARANTEE_DENY (a refusal's reason), GUARANTEE_NOTICE (what was put
# back), and GUARANTEE_WARNINGS (for the person). See d003.

# The guards on tool calls, in order, each "<file>:<setting>": coreIntegrity
# is a guarantee and can't be switched off; the rest are default guards.
GUARANTEE_GUARDS=(core-integrity:coreIntegrity git-dir:gitDir remote-exec:remoteExec http:http)
GUARANTEE_FIXED_GUARDS=" coreIntegrity "
GUARANTEE_SETTINGS=""

core.guarantees.dispatch::reset() {
  GUARANTEE_SETTINGS=""
  GUARANTEE_UNREADABLE=false
  GUARANTEE_SETTINGS_FILES=""
  GUARANTEE_SESSION=""
  GUARANTEE_HARNESS=""
  GUARANTEE_CALL=""
  GUARANTEE_DIRECTORY=""
  GUARANTEE_WATCHED=false
  GUARANTEE_BACKGROUND=false
  GUARANTEE_RUNNING=true
  GUARANTEE_REPLY=""
  GUARANTEE_CONTINUED=false
  GUARANTEE_REPLIES_STYLE=""
  GUARANTEE_PROMPT=""
  GUARANTEE_TOOL=""
  GUARANTEE_COMMAND=""
  GUARANTEE_PATHS=""
  GUARANTEE_URL=""
  GUARANTEE_CONTENT=""
  GUARANTEE_OLD=()
  GUARANTEE_NEW=()
  GUARANTEE_ALL=()
  GUARANTEE_NOTICE=""
  GUARANTEE_CONTEXT=""
  GUARANTEE_DENY=""
  GUARANTEE_WARNINGS=()
}

# Runs the guarantees of the neutral <event>: session, agent, prompt, tool
# (about to run), after (it ran, or failed), settings (the harness's changed,
# and aren't applied yet), stop, or mod (the harness's mod loaded, f013).
core.guarantees.dispatch::run() {
  case "$1" in
    session | agent)
      hey::use core.guarantees.session
      core.guarantees.session::block "$1"
      if [ "$1" = session ] && [ -n "$GUARANTEE_SESSION" ]; then
        hey::use core.guarantees.mod
        core.guarantees.mod::started
      fi
      ;;
    mod)
      hey::use core.guarantees.mod
      core.guarantees.mod::beat
      ;;
    prompt)
      hey::use core.guarantees.flags core.guarantees.replies core.guarantees.watch
      core.guarantees.watch::settle session
      GUARANTEE_CONTEXT=$(
        [ -z "$GUARANTEE_NOTICE" ] || printf '%s\n' "$GUARANTEE_NOTICE"
        core.guarantees.replies::pending
        core.guarantees.flags::directives "$GUARANTEE_PROMPT"
      )
      ;;
    stop)
      hey::use core.guarantees.replies core.guarantees.watch
      core.guarantees.replies::check
      core.guarantees.watch::settle session
      ;;
    after)
      hey::use core.guarantees.watch
      core.guarantees.watch::settle call
      GUARANTEE_CONTEXT="$GUARANTEE_NOTICE"
      ;;
    settings)
      hey::use core.guarantees.watch
      core.guarantees.watch::settle none
      ;;
    tool)
      core.guarantees.dispatch::guard
      if [ -z "$GUARANTEE_DENY" ] && $GUARANTEE_WATCHED; then
        hey::use core.guarantees.watch
        core.guarantees.watch::start || core.guarantees.dispatch::deny HEY-G-UNWATCHED || true
      fi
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

# A tool call through every guard that's on, the first refusal winning. Each
# refuses only what the call surely does. An event whose fields can't be read
# is refused, as there's no telling what the call is.
core.guarantees.dispatch::guard() {
  local entry file setting
  hey::use core.guarantees.calls
  if $GUARANTEE_UNREADABLE; then
    core.guarantees.dispatch::deny HEY-G-UNREADABLE || true
    return 0
  fi
  core.guarantees.calls::read
  for entry in "${GUARANTEE_GUARDS[@]}"; do
    file="${entry%%:*}"
    setting="${entry#*:}"
    if [[ "$GUARANTEE_FIXED_GUARDS" != *" $setting "* ]] && core.guarantees.dispatch::is_off "$setting"; then
      continue
    fi
    hey::use "core.guarantees.guards.$file"
    "core.guarantees.guards.$file::check" || return 0
  done
}

# Whether the person turned guard <setting> off in hey.json. The guards' part of
# it is read once; a value kept in .env is asked the settings for.
core.guarantees.dispatch::is_off() {
  if [ -z "$GUARANTEE_SETTINGS" ]; then
    hey::use framework.helpers.json
    GUARANTEE_SETTINGS=$(framework.helpers.json::encoded "$(cat -- "$SETTINGS_FILE" 2>/dev/null)" .guards)
    GUARANTEE_SETTINGS="${GUARANTEE_SETTINGS:-null}"
  fi
  case "$GUARANTEE_SETTINGS" in
    *'"@env:'*) [ "$(hey::setting "guards.$1" true 2>/dev/null)" = false ] ;;
    *) [[ "$GUARANTEE_SETTINGS" == *"\"$1\":false"* ]] ;;
  esac
}

# <text>, a file's content, as the call would leave it: a Write's content, or
# every edit in turn, in its first place or in all of them.
core.guarantees.dispatch::after() {
  local text="$1" index old rest
  if [ "$GUARANTEE_TOOL" = Write ]; then
    printf '%s' "$GUARANTEE_CONTENT"
    return 0
  fi
  for ((index = 0; index < ${#GUARANTEE_OLD[@]}; index++)); do
    old="${GUARANTEE_OLD[index]}"
    [ -n "$old" ] || { text="${GUARANTEE_NEW[index]}$text"; continue; }
    rest="$text"
    text=""
    while [[ "$rest" == *"$old"* ]]; do
      text="$text${rest%%"$old"*}${GUARANTEE_NEW[index]}"
      rest="${rest#*"$old"}"
      [ "${GUARANTEE_ALL[index]}" = true ] || break
    done
    text="$text$rest"
  done
  printf '%s' "$text"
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
