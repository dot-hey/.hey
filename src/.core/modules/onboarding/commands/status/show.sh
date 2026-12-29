# shellcheck shell=bash

DESCRIPTION="Show where the work stands: dotHey's status code and the latest feature's stage."
HIDDEN=true
FOR_AGENTS=true
JSON=true

hey::use framework.console.output framework.helpers.json core.guarantees.codes core.guarantees.session core.modules.onboarding.service

usage() {
  cat <<EOF2
Prints dotHey's status code (READY, or the setup step that's due) and the
feature changed last, with its stage: documented, planned, or built. For
dotHey's own interface (the mod's band); not listed.

Usage:
  bash hey status:show [--json]

Options:
  --json       Print {"status", "message", "meaning", "next", "version", "setup":
               {"harnesses", "pending"}, "feature": {"id", "name", "stage"} | null, "ui": {"toasts",
               "promptLine", "answerLine"}, "keybindings": [{"context", "bindings"}],
               "metrics": {"log"}, "tests": {"commands"}};
               "message" is the status with its meaning and next step,
               "meaning" the meaning alone, "next" the step alone, "version" the release installed or null, the last four
               the settings the interface follows.
  -h, --help   Show this help.
EOF2
}

# The newest fNNN--<slug>.md record in Features/.
newest_feature() {
  local newest
  newest=$(core.modules.onboarding.service::newest_first "$FEATURES_DIR" "$FEATURE_PREFIX" | head -n 1)
  [ -n "$newest" ] && printf '%s\n' "$newest"
}

# Whether the setting <path> is on: only true turns it on.
switch() {
  if [ "$(hey::setting "$1" false 2>/dev/null)" = true ]; then printf 'true'; else printf 'false'; fi
}

# <text> as a JSON string, or null when it's empty.
string_or_null() {
  if [ -n "$1" ]; then framework.helpers.json::string "$1"; else printf 'null'; fi
}

# The state's list at <path>, as JSON; [] when it isn't one.
state_list() {
  local list
  list=$(hey::state "$1" "[]" 2>/dev/null) || list="[]"
  case "$list" in "["*) printf '%s' "$list" ;; *) printf '[]' ;; esac
}

# What <code> means, alone.
code_meaning() {
  local row
  row=$(core.guarantees.codes::row "$1") || return 0
  printf '%s' "${row%%$'\t'*}"
}

# What <code> says to do next, alone.
next_step() {
  local row
  row=$(core.guarantees.codes::row "$1") || return 0
  printf '%s' "${row#*$'\t'}"
}

# The setting's list at <path>, as JSON; [] when it isn't one. Gives the
# project's test commands, and the interface's keybindings, laid out as
# Claude Code's keybindings.json lays its "bindings".
setting_list() {
  local list
  list=$(hey::setting "$1" "[]" 2>/dev/null) || list="[]"
  case "$list" in "["*) printf '%s' "$list" ;; *) printf '[]' ;; esac
}

handle() {
  local status file name feature=null
  [ $# -eq 0 ] || framework.console.output::fail_as "$EXIT_USAGE" "status:show takes no arguments."
  status=$(core.guarantees.session::status)
  if file=$(newest_feature); then
    name="${file##*/}"
    name="${name%.md}"
    feature=$(printf '{"id":%s,"name":%s,"stage":%s}' "$(framework.helpers.json::string "${name%%--*}")" \
      "$(framework.helpers.json::string "${name#*--}")" "$(framework.helpers.json::string "$(core.modules.onboarding.service::stage_of "$file")")")
  fi
  if $HEY_JSON; then
    printf '{"status":%s,"message":%s,"meaning":%s,"next":%s,"version":%s,"setup":{"harnesses":%s,"pending":%s},"feature":%s,"ui":{"toasts":%s,"promptLine":%s,"answerLine":%s},"keybindings":%s,"metrics":{"log":%s},"tests":{"commands":%s}}\n' \
      "$(framework.helpers.json::string "$status")" "$(framework.helpers.json::string "$(core.guarantees.codes::line "$status")")" \
      "$(string_or_null "$(code_meaning "$status")")" "$(string_or_null "$(next_step "$status")")" "$(string_or_null "$(hey::version)")" "$(state_list setup.harnesses)" "$(state_list setup.pending)" \
      "$feature" "$(switch ui.toasts)" "$(switch ui.promptLine)" "$(switch ui.answerLine)" "$(setting_list keybindings)" "$(switch metrics.log)" "$(setting_list tests.commands)"
  elif [ "$feature" = null ]; then
    printf '%s\n' "$status"
  else
    printf '%s · %s %s · %s\n' "$status" "${name%%--*}" "${name#*--}" "$(core.modules.onboarding.service::stage_of "$file")"
  fi
}
