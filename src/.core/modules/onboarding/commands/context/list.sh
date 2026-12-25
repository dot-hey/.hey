# shellcheck shell=bash

DESCRIPTION="List the project's context and its active records."
HIDDEN=true
FOR_AGENTS=true
JSON=true

hey::use framework.console.output framework.helpers.json framework.helpers.frontmatter framework.helpers.record core.guarantees.session core.modules.onboarding.service

# The statuses of a record still in play, by kind.
CONTEXT_ACTIVE_DECISIONS=" draft proposed accepted "
CONTEXT_ACTIVE_XRAYS=" open discussing blocked "
# The task service whose tasks are files here, so they can be counted.
CONTEXT_FILE_TASKS="file"
# What marks a point waiting for a reply in an xray.
CONTEXT_WAITING="🛎️"

usage() {
  cat <<EOF2
Lists the project's rules and context files, and its active features,
decisions and xrays, newest first, with a count of every record of each kind.
For dotHey's own interface (the mod's status panel); not listed.

Usage:
  bash hey context:list [--json]

Options:
  --json       Print {"dir", "rules": [{"path", "name"}], "files": [{"path",
               "name"}], "features": [{"id", "name", "stage"}], "decisions":
               [{"id", "name", "status"}], "xrays": [{"id", "name", "status",
               "waiting"}], "counts": {"decisions", "features", "notes",
               "tasks", "xrays"}}; tasks is null when they aren't files here.
  -h, --help   Show this help.
EOF2
}

# A JSON list of the objects on stdin, one a line.
as_list() {
  local items
  items=$(paste -sd ',' -)
  printf '[%s]' "$items"
}

# <path>'s id and name, as '"id":…,"name":…'.
record_fields() {
  local name="${1##*/}"
  name="${name%.md}"
  printf '"id":%s,"name":%s' "$(framework.helpers.json::string "${name%%--*}")" "$(framework.helpers.json::string "${name#*--}")"
}

# The context files of <role> (rule or index), as {"path", "name"} lines.
context_files() {
  local role file
  while IFS=$'\t' read -r role file; do
    [ "$role" = "$1" ] || continue
    printf '{"path":%s,"name":%s}\n' "$(framework.helpers.json::string "$(hey::relative "$file")")" "$(framework.helpers.json::string "${file##*/}")"
  done < <(core.guarantees.session::files)
}

features() {
  local file
  while IFS= read -r file; do
    printf '{%s,"stage":%s}\n' "$(record_fields "$file")" "$(framework.helpers.json::string "$(core.modules.onboarding.service::stage_of "$file")")"
  done < <(core.modules.onboarding.service::newest_first "$FEATURES_DIR" "$FEATURE_PREFIX")
}

decisions() {
  local file status
  while IFS= read -r file; do
    status=$(framework.helpers.frontmatter::field "$file" status)
    [[ "$CONTEXT_ACTIVE_DECISIONS" == *" $status "* ]] || continue
    printf '{%s,"status":%s}\n' "$(record_fields "$file")" "$(framework.helpers.json::string "$status")"
  done < <(core.modules.onboarding.service::newest_first "$DECISIONS_DIR" "$DECISION_PREFIX")
}

# The points of <xray> waiting for a reply, its template's legend left out.
waiting() {
  grep -v '^<!--' -- "$1" | grep -c -- "$CONTEXT_WAITING" || true
}

xrays() {
  local file status
  while IFS= read -r file; do
    status=$(framework.helpers.frontmatter::field "$file" status)
    [[ "$CONTEXT_ACTIVE_XRAYS" == *" $status "* ]] || continue
    printf '{%s,"status":%s,"waiting":%s}\n' "$(record_fields "$file")" "$(framework.helpers.json::string "$status")" "$(waiting "$file")"
  done < <(core.modules.onboarding.service::newest_first "$XRAYS_DIR" "$XRAY_PREFIX")
}

# How many records of <prefix> <dir> holds.
count() {
  framework.helpers.record::files "$1" "$2" | grep -c . || true
}

# The tasks kept as files here, or null when they're kept elsewhere.
task_count() {
  if [ "$(hey::setting tasks.service "" 2>/dev/null)" = "$CONTEXT_FILE_TASKS" ]; then count "$TASKS_DIR" "$TASK_PREFIX"; else printf 'null'; fi
}

handle() {
  [ $# -eq 0 ] || framework.console.output::fail_as "$EXIT_USAGE" "context:list takes no arguments."
  printf '{"dir":%s,"rules":%s,"files":%s,"features":%s,"decisions":%s,"xrays":%s,"counts":{"decisions":%s,"features":%s,"notes":%s,"tasks":%s,"xrays":%s}}\n' \
    "$(framework.helpers.json::string "$(hey::relative "$DOTHEY_ROOT")")" \
    "$(context_files rule | as_list)" "$(context_files index | as_list)" \
    "$(features | as_list)" "$(decisions | as_list)" "$(xrays | as_list)" \
    "$(count "$DECISIONS_DIR" "$DECISION_PREFIX")" "$(count "$FEATURES_DIR" "$FEATURE_PREFIX")" "$(count "$NOTES_DIR" "$NOTE_PREFIX")" \
    "$(task_count)" "$(count "$XRAYS_DIR" "$XRAY_PREFIX")"
}
