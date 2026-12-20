# shellcheck shell=bash

DESCRIPTION="Record the commands that run the project's tests."
DOCS="configuration/settings"
JSON=true

hey::use framework.console.args framework.console.output framework.helpers.json

TESTS_SETTING="tests.commands"
TESTS_COMMAND_LIMIT=200

usage() {
  cat <<EOF
Records the commands that run this project's tests ($TESTS_SETTING in
$(hey::relative "$SETTINGS_FILE")), in place of those recorded before, so
dotHey's interfaces know a test run when they see one. Without a command, it
shows those recorded. The common test runners are known without it.

Usage:
  bash hey setup:tests [<command>...] [--json]

Arguments:
  <command>    What runs the tests, as it's typed, in quotes: only the part
               that's the same each time, without files or filters.

Options:
  --json       Print {"commands": [...]}.
  -h, --help   Show this help.

Examples:
  bash hey setup:tests "./check.sh" "docker compose exec app bin/verify"
  bash hey setup:tests
EOF
}

# The commands recorded, as a JSON list.
recorded() {
  local list
  list=$(hey::setting "$TESTS_SETTING" "[]" 2>/dev/null) || list="[]"
  case "$list" in "["*) printf '%s\n' "$list" ;; *) printf '[]\n' ;; esac
}

show() {
  local commands
  commands=$(recorded)
  if $HEY_JSON; then
    printf '{"commands":%s}\n' "$commands"
  elif [ "$commands" = "[]" ]; then
    framework.console.output::line "No test commands recorded, so only the common test runners are known."
  else
    framework.helpers.json::values "$commands" '.[]'
  fi
}

handle() {
  local command list="" seen=$'\n'
  for command in "$@"; do
    case "$command" in -*) framework.console.args::unexpected "$command" ;; esac
    [[ "$command" =~ [^[:space:]] ]] || framework.console.args::invalid "A test command can't be empty."
    ! [[ "$command" =~ [[:cntrl:]] ]] || framework.console.args::invalid "A test command takes one line."
    [ "${#command}" -le "$TESTS_COMMAND_LIMIT" ] || framework.console.args::invalid "A test command takes up to $TESTS_COMMAND_LIMIT characters: leave out files and filters."
    [[ "$seen" != *$'\n'"$command"$'\n'* ]] || continue
    seen="$seen$command"$'\n'
    list="$list${list:+,}$(framework.helpers.json::string "$command")"
  done
  if [ $# -gt 0 ]; then
    hey::save_setting "$TESTS_SETTING" "[$list]" || exit
    $HEY_JSON || framework.console.output::success "Recorded the project's test commands."
  fi
  show
}
