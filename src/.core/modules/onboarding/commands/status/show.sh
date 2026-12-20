# shellcheck shell=bash

DESCRIPTION="Show where the work stands: dotHey's status code and the latest feature's stage."
HIDDEN=true
FOR_AGENTS=true
JSON=true

hey::use framework.console.output framework.helpers.json core.guarantees.codes core.guarantees.session

usage() {
  cat <<EOF2
Prints dotHey's status code (READY, or the setup step that's due) and the
feature changed last, with its stage: documented, planned, or built. For
dotHey's own interface (the mod's band); not listed.

Usage:
  bash hey status:show [--json]

Options:
  --json       Print {"status", "message", "feature": {"id", "name", "stage"}
               | null, "ui": {"toasts", "promptLine"}, "metrics": {"log"},
               "tests": {"commands"}}; "message" is the status with its
               meaning and next step, the last three the settings the
               interface follows.
  -h, --help   Show this help.
EOF2
}

# The newest fNNN--<slug>.md record in Features/.
newest_feature() {
  local file newest=""
  for file in "$FEATURES_DIR"/"$FEATURE_PREFIX"[0-9][0-9][0-9]--*.md; do
    [ -f "$file" ] || continue
    [ -z "$newest" ] || [ "$file" -nt "$newest" ] || continue
    newest="$file"
  done
  [ -n "$newest" ] && printf '%s\n' "$newest"
}

# A record's stage from its sections: built (a File Map, no plan), planned
# (a plan), or documented.
stage_of() {
  awk '
    /^## / { section = substr($0, 4); next }
    section == "Implementation Plan" && /[^[:space:]]/ && $0 != "None" { plan = 1 }
    section == "File Map" && /[^[:space:]]/ && $0 != "None" { map = 1 }
    END { print (plan ? "planned" : (map ? "built" : "documented")) }
  ' "$1"
}

# Whether the setting <path> is on: only true turns it on.
switch() {
  if [ "$(hey::setting "$1" false 2>/dev/null)" = true ]; then printf 'true'; else printf 'false'; fi
}

# The project's test commands, as a JSON list.
test_commands() {
  local list
  list=$(hey::setting tests.commands "[]" 2>/dev/null) || list="[]"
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
      "$(framework.helpers.json::string "${name#*--}")" "$(framework.helpers.json::string "$(stage_of "$file")")")
  fi
  if $HEY_JSON; then
    printf '{"status":%s,"message":%s,"feature":%s,"ui":{"toasts":%s,"promptLine":%s},"metrics":{"log":%s},"tests":{"commands":%s}}\n' "$(framework.helpers.json::string "$status")" \
      "$(framework.helpers.json::string "$(core.guarantees.codes::line "$status")")" "$feature" "$(switch ui.toasts)" "$(switch ui.promptLine)" "$(switch metrics.log)" "$(test_commands)"
  elif [ "$feature" = null ]; then
    printf '%s\n' "$status"
  else
    printf '%s · %s %s · %s\n' "$status" "${name%%--*}" "${name#*--}" "$(stage_of "$file")"
  fi
}
