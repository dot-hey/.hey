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
# The task statuses still in play.
CONTEXT_ACTIVE_TASKS=" todo doing paused "
# What marks a point waiting for a reply in an xray.
CONTEXT_WAITING="🛎️"
# dotHey's own instructions file, the one it links for every harness.
CONTEXT_AGENTS_FILE="$DOTHEY_ROOT/AGENTS.md"
# Where the project keeps its reports, and what a links map row's kind and
# origin say of an instruction file a harness's import appends.
CONTEXT_REPORTS_DIR="$DOTHEY_ROOT/Reports"
CONTEXT_APPEND_KIND="append"
CONTEXT_HARNESS_ORIGIN="@harness:"
# The links map's origins of dotHey's and the plugins' skills and agents.
CONTEXT_SKILL_ORIGINS=" @dotheySkills @pluginsSkills "
CONTEXT_AGENT_ORIGINS=" @dotheyAgents @pluginsAgents "

usage() {
  cat <<EOF2
Lists the project's instructions, context and work, as dotHey sorts them:
instructions (AGENTS.md, the harness files dotHey's links append, USER.md,
and the files marked type: rule), the other context files, the active
features, decisions, xrays and tasks, the notes and reports, newest first,
and the skills and agents dotHey links, with a count of every record of each
kind. For dotHey's own interface (the mod's status panel); not listed.

Usage:
  bash hey context:list [--json]

Options:
  --json       Print {"dir", "project": {"name", "description"},
               "instructions": [{"path", "name"}], "files": [{"path",
               "name"}], "features": [{"id", "name", "path", "stage"}],
               "decisions": [{"id", "name", "path", "status"}], "notes":
               [{"id", "name", "path"}], "xrays": [{"id", "name", "path",
               "status", "waiting"}], "reports": [{"path", "name"}],
               "tasks": [{"id", "title", "path", "status"}], "skills":
               [<name>], "agents": [<name>], "counts": {"decisions",
               "features", "notes", "reports", "tasks", "xrays"}}; tasks is
               null when they aren't files here, and a project name or
               description null when hey.json holds no text for it.
  -h, --help   Show this help.
EOF2
}

# A JSON list of the objects on stdin, one a line.
as_list() {
  local items
  items=$(paste -sd ',' -)
  printf '[%s]' "$items"
}

# <path>'s id, name and path from the project's root, as
# '"id":…,"name":…,"path":…'.
record_fields() {
  local name="${1##*/}"
  name="${name%.md}"
  printf '"id":%s,"name":%s,"path":%s' "$(framework.helpers.json::string "${name%%--*}")" "$(framework.helpers.json::string "${name#*--}")" "$(framework.helpers.json::string "$(hey::relative "$1")")"
}

# <file> as a {"path", "name"} line.
file_entry() {
  printf '{"path":%s,"name":%s}\n' "$(framework.helpers.json::string "$(hey::relative "$1")")" "$(framework.helpers.json::string "${1##*/}")"
}

# The context files of <role> (rule or index), one path a line; dotHey's own
# AGENTS.md is an instruction, never one of them.
context_paths() {
  local role file
  while IFS=$'\t' read -r role file; do
    [ "$role" = "$1" ] && [ "$file" != "$CONTEXT_AGENTS_FILE" ] && printf '%s\n' "$file"
  done < <(core.guarantees.session::files)
}

# The files the links map appends a harness's import to, one path a line:
# each a file inside the project, never outside it.
harness_files() {
  local kind origin destination
  while IFS=$'\t' read -r _ kind origin destination; do
    [ "$kind" = "$CONTEXT_APPEND_KIND" ] && [ "${origin#"$CONTEXT_HARNESS_ORIGIN"}" != "$origin" ] || continue
    [[ "$destination" != /* ]] && guards::stays_inside "$destination" || continue
    [ -f "$BASE/$destination" ] && [ ! -L "$BASE/$destination" ] && printf '%s\n' "$BASE/$destination"
  done < <(paths::links_rows 2>/dev/null)
}

# The instructions, in order: dotHey's AGENTS.md, the harness files, USER.md
# and the rules; each once.
instructions() {
  {
    [ ! -f "$CONTEXT_AGENTS_FILE" ] || printf '%s\n' "$CONTEXT_AGENTS_FILE"
    harness_files
    [ ! -f "$USER_FILE" ] || printf '%s\n' "$USER_FILE"
    context_paths rule
  } | awk '!seen[$0]++' | while IFS= read -r file; do file_entry "$file"; done
}

context_files() {
  context_paths index | while IFS= read -r file; do file_entry "$file"; done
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

notes() {
  local file
  while IFS= read -r file; do
    printf '{%s}\n' "$(record_fields "$file")"
  done < <(core.modules.onboarding.service::newest_first "$NOTES_DIR" "$NOTE_PREFIX")
}

# The reports' Markdown files, newest first.
report_files() {
  local file files=()
  for file in "$CONTEXT_REPORTS_DIR"/*.md; do
    [ -f "$file" ] && files+=("$file")
  done
  [ ${#files[@]} -gt 0 ] || return 0
  ls -1t -- "${files[@]}"
}

reports() {
  local file
  while IFS= read -r file; do
    printf '{"path":%s,"name":%s}\n' "$(framework.helpers.json::string "$(hey::relative "$file")")" "$(framework.helpers.json::string "$(basename -- "$file" .md)")"
  done < <(report_files)
}

# Whether the tasks are kept as files here.
tasks_are_files() {
  [ "$(hey::setting tasks.service "" 2>/dev/null)" = "$CONTEXT_FILE_TASKS" ]
}

# The tasks still in play, newest first, or null when they're kept elsewhere.
tasks() {
  local file status
  tasks_are_files || { printf 'null'; return 0; }
  while IFS= read -r file; do
    status=$(framework.helpers.frontmatter::field "$file" status)
    [[ "$CONTEXT_ACTIVE_TASKS" == *" $status "* ]] || continue
    printf '{"id":%s,"title":%s,"path":%s,"status":%s}\n' "$(framework.helpers.json::string "$(basename -- "${file%%--*}")")" "$(framework.helpers.json::string "$(framework.helpers.frontmatter::field "$file" title)")" "$(framework.helpers.json::string "$(hey::relative "$file")")" "$(framework.helpers.json::string "$status")"
  done < <(core.modules.onboarding.service::newest_first "$TASKS_DIR" "$TASK_PREFIX") | as_list
}

# Whether the links map links an origin of <origins>.
links_any() {
  local origin
  while IFS=$'\t' read -r _ _ origin _; do
    [[ "$1" == *" $origin "* ]] && return 0
  done < <(paths::links_rows 2>/dev/null)
  return 1
}

# hey.json's project.<key> as a JSON string, or null when it's missing,
# empty or not text.
project_text() {
  local value
  value=$(hey::json_value "$SETTINGS_FILE" ".project.$1" 2>/dev/null) || { printf 'null'; return 0; }
  case "$value" in
    '""') printf 'null' ;;
    \"*) printf '%s' "$value" ;;
    *) printf 'null' ;;
  esac
}

# The roots link reads skills and agents from: dotHey's parts, then plugins.
set_roots() {
  paths::modules
  paths::plugins
}

# The names of the skills (or agents) dotHey links, sorted, each once.
skill_names() {
  local root entry
  links_any "$CONTEXT_SKILL_ORIGINS" || return 0
  while IFS= read -r root; do
    for entry in "$root"/skills/*/SKILL.md; do
      [ -f "$entry" ] && basename -- "$(dirname -- "$entry")"
    done
  done < <(set_roots)
}

agent_names() {
  local root entry
  links_any "$CONTEXT_AGENT_ORIGINS" || return 0
  while IFS= read -r root; do
    for entry in "$root"/agents/*.md; do
      [ -f "$entry" ] && basename -- "$entry" .md
    done
  done < <(set_roots)
}

# <names> on stdin, one a line, as a sorted JSON list of strings.
name_list() {
  local name
  LC_ALL=C sort -u | while IFS= read -r name; do framework.helpers.json::string "$name"; done | as_list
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
  if tasks_are_files; then count "$TASKS_DIR" "$TASK_PREFIX"; else printf 'null'; fi
}

handle() {
  [ $# -eq 0 ] || framework.console.output::fail_as "$EXIT_USAGE" "context:list takes no arguments."
  printf '{"dir":%s,"project":{"name":%s,"description":%s},"instructions":%s,"files":%s,"features":%s,"decisions":%s,"notes":%s,"xrays":%s,"reports":%s,"tasks":%s,"skills":%s,"agents":%s,"counts":{"decisions":%s,"features":%s,"notes":%s,"reports":%s,"tasks":%s,"xrays":%s}}\n' \
    "$(framework.helpers.json::string "$(hey::relative "$DOTHEY_ROOT")")" \
    "$(project_text name)" "$(project_text description)" \
    "$(instructions | as_list)" "$(context_files | as_list)" \
    "$(features | as_list)" "$(decisions | as_list)" "$(notes | as_list)" "$(xrays | as_list)" "$(reports | as_list)" \
    "$(tasks)" "$(skill_names | name_list)" "$(agent_names | name_list)" \
    "$(count "$DECISIONS_DIR" "$DECISION_PREFIX")" "$(count "$FEATURES_DIR" "$FEATURE_PREFIX")" "$(count "$NOTES_DIR" "$NOTE_PREFIX")" \
    "$(report_files | grep -c . || true)" "$(task_count)" "$(count "$XRAYS_DIR" "$XRAY_PREFIX")"
}
