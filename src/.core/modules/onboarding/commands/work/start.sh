# shellcheck shell=bash

DESCRIPTION="Plan a piece of work from dotHey's stages, so its progress shows."
HIDDEN=true
FOR_AGENTS=true
JSON=true

hey::use framework.console.args framework.console.output framework.helpers.json framework.helpers.text core.modules.onboarding.service

WORK_FINISH='bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"'

usage() {
  cat <<EOF2
Plans a piece of work from the stages it takes, for work that no dotHey skill
runs from start to end. It prints the plan as an event (hey.work.started),
which dotHey's interfaces show the progress by, then each stage's guide. It
changes nothing. Not listed.

Usage:
  bash hey work:start <title> --stages <stage>[,<stage>...] [--json]

Arguments:
  <title>            What the work is, in a few words.

Options:
  --stages <list>    Required. The stages it takes, separated by commas:
                     specifying, planning, writing-tests, coding, verifying,
                     documenting.
  --json             Print the event with "guides": [{"stage", "guide"}].
  -h, --help         Show this help.

Examples:
  bash hey work:start "Fix the login redirect" --stages writing-tests,coding,verifying

Notes:
  - The stages move on their own, by the files changed and the tests run.
  - To change the plan, run it again with the same title: the stages done stay.
  - Another title starts another piece of work.
EOF2
}

# The stages that can be planned, those with a guide, one "<id>\t<guide>" line
# each.
plannable() {
  local index=0 id guide
  while id=$(framework.helpers.json::values "$1" ".stages[$index].id") && [ -n "$id" ]; do
    guide=$(framework.helpers.json::values "$1" ".stages[$index].guide")
    [ -z "$guide" ] || printf '%s\t%s\n' "$id" "$guide"
    index=$((index + 1))
  done
}

handle() {
  local title="" wanted="" stages="" stage known guide guides="" lines="" core event
  while [ $# -gt 0 ]; do
    case "$1" in
      --stages) framework.console.args::require_value "$@"; wanted="$2"; shift 2 ;;
      -*) framework.console.args::unexpected "$1" ;;
      *) [ -z "$title" ] || framework.console.args::unexpected "$1"; title="$1"; shift ;;
    esac
  done
  title=$(framework.helpers.text::oneline <<< "$title")
  [ -n "$title" ] || framework.console.args::invalid "The work needs a title."
  core=$(cat -- "$CORE_DIR/events.json")
  known=$(plannable "$core")
  while IFS= read -r stage; do
    [ -n "$stage" ] || continue
    guide=$(awk -F '\t' -v stage="$stage" '$1 == stage { print $2 }' <<< "$known")
    [ -n "$guide" ] || framework.console.args::invalid "There's no stage $stage to plan. The stages are: $(cut -f 1 <<< "$known" | tr '\n' ',' | sed 's/,$//; s/,/, /g')."
    [[ ",$stages," != *",$stage,"* ]] || continue
    stages="$stages${stages:+,}$stage"
    lines="$lines- $stage: $guide"$'\n'
    guides="$guides${guides:+,}{\"stage\":$(framework.helpers.json::string "$stage"),\"guide\":$(framework.helpers.json::string "$guide")}"
  done < <(framework.console.args::split "$wanted")
  [ -n "$stages" ] || framework.console.args::invalid "The work needs --stages, separated by commas."
  event=$(core.modules.onboarding.service::envelope hey.work.started "$(framework.helpers.json::values "$core" .version)" title "$title" stages "$stages")
  if $HEY_JSON; then
    printf '%s,"guides":[%s]}\n' "${event%\}}" "$guides"
    return 0
  fi
  printf '%s\n\n%s\nThe stages move on their own as you work. Once it is all done, run in a call of its own:\n%s\n' "$event" "$lines" "$WORK_FINISH"
}
