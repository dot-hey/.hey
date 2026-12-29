# shellcheck shell=bash

# Hooks: dotHey's dispatcher entries in a harness's settings file, one per
# event, each running bash hey hooks:run (d003). Merged with what the file
# holds, never replacing it; dotHey's entries are the groups whose command
# runs hooks:run, so nothing records them. Data: .hooks {file, command (with
# {event}), commands {<event>: <command>} (an event that runs another),
# events[], unwatched[] (the tools that do only what their fields say),
# blocking[] (the events whose hook fails closed), parts
# {<event>: <n>} (an event whose answer comes in <n> hooks, each run with
# --part, for a harness that caps one hook's answer), record {command,
# events[], session, transcripts[], copyOn[], waitFor[]} (the activity log's
# own hooks, while metrics.log is on: the events recorded, the paths in their
# input to the session's id and to transcripts, the events that copy those,
# and the ones the harness waits for)}.

hey::use framework.helpers.json core.harnesses.harness

HOOKS_MARK="hooks:run"
HOOKS_RECORD_MARK="metrics:record"

# The project path of <id>'s settings file, or nothing when it declares none.
core.harnesses.capabilities.hooks::file() {
  local path
  path=$(core.harnesses.harness::data "$1" .hooks.file) && [ -n "$path" ] || return 1
  core.harnesses.harness::project_path "$path"
}

# dotHey's matcher group for <id>'s <event>, compact JSON.
core.harnesses.capabilities.hooks::entry() {
  local id="$1" event="$2" command failure="" parts part=1 hooks="" suffix=""
  command=$(core.harnesses.harness::data "$id" ".hooks.commands.$event")
  [ -n "$command" ] || command=$(core.harnesses.harness::data "$id" .hooks.command)
  command="${command//\{event\}/$event}"
  core.harnesses.harness::data "$id" '.hooks.blocking[]' | grep -qxF -- "$event" && failure=',"onFailure":"block"'
  parts=$(core.harnesses.harness::data "$id" ".hooks.parts.$event")
  [[ "$parts" =~ ^[1-9][0-9]*$ ]] || parts=1
  while [ "$part" -le "$parts" ]; do
    [ "$parts" -eq 1 ] || suffix=" --part $part"
    hooks="$hooks${hooks:+,}{\"type\":\"command\",\"command\":$(framework.helpers.json::string "$command$suffix")$failure}"
    part=$((part + 1))
  done
  printf '{"hooks":[%s]}' "$hooks"
}

# Whether the activity log is on (metrics.log).
core.harnesses.capabilities.hooks::is_recording() {
  [ "$(hey::setting metrics.log false 2>/dev/null)" = true ]
}

# Whether <id>'s .hooks.record.<list> has <event>: copyOn (transcripts are
# copied after it) or waitFor (the harness waits while it's recorded, as it
# may stop what still runs in the background). The list is read whole first:
# under pipefail, a grep -q that stops at its match can fail the pipe.
core.harnesses.capabilities.hooks::is_recorded_as() {
  local events
  events=$(core.harnesses.harness::data "$1" ".hooks.record.$2[]")
  [[ $'\n'"$events"$'\n' == *$'\n'"$3"$'\n'* ]]
}

# The group that records <id>'s <event> in the activity log, compact JSON: in
# the background, so the harness never waits for it, but for waitFor's events.
core.harnesses.capabilities.hooks::record_entry() {
  local command background=',"async":true'
  command=$(core.harnesses.harness::data "$1" .hooks.record.command)
  ! core.harnesses.capabilities.hooks::is_recorded_as "$1" waitFor "$2" || background=""
  printf '{"hooks":[{"type":"command","command":%s%s}]}' "$(framework.helpers.json::string "${command//\{event\}/$2}")" "$background"
}

# Whether <document> holds one of dotHey's entries squeezed into a line.
core.harnesses.capabilities.hooks::is_squeezed() {
  grep -E "\"hooks\"[[:space:]]*:[[:space:]]*\[.*($HOOKS_MARK|$HOOKS_RECORD_MARK)" <<< "$1" >/dev/null
}

# <document> with dotHey's entries for <id> in (on) or out (off), the rest
# as written; fails on a document that isn't JSON. The entries are always laid
# out a line per member, those already there in one line too; the whole
# document is when it's new (empty) or a single line.
core.harnesses.capabilities.hooks::merge() {
  local id="$1" document="$2" mode="$3" event groups dispatched recorded="" wanted="" format=--keep-format squeezed=false
  [ -n "$document" ] || { document="{}"; format=""; }
  [ -n "$(framework.helpers.json::encoded "$document" .)" ] || return 1
  if [ "$mode" = on ]; then
    [[ "$document" == *$'\n'* ]] || format=""
    ! core.harnesses.capabilities.hooks::is_squeezed "$document" || squeezed=true
  fi
  [ "$mode" = off ] || [ "$(framework.helpers.json::encoded "$document" .hooks)" != null ] \
    || document=$(framework.helpers.json::set "$document" .hooks '{}' $format) || return 1
  dispatched=$(core.harnesses.harness::data "$id" '.hooks.events[]')
  # The recorded events matter only to add their hooks or to take them back
  if [ "$mode" = on ] && core.harnesses.capabilities.hooks::is_recording; then
    recorded=$(core.harnesses.harness::data "$id" '.hooks.record.events[]')
    wanted="$recorded"
  elif [[ "$document" == *"$HOOKS_RECORD_MARK"* ]]; then
    recorded=$(core.harnesses.harness::data "$id" '.hooks.record.events[]')
  fi
  while IFS= read -r event; do
    groups=$(framework.helpers.json::encoded "$document" ".hooks.${event}[]" | grep -vF -e "$HOOKS_MARK" -e "$HOOKS_RECORD_MARK" | paste -sd, -)
    if [ "$mode" = on ] && [[ $'\n'"$dispatched"$'\n' == *$'\n'"$event"$'\n'* ]]; then
      groups="$groups${groups:+,}$(core.harnesses.capabilities.hooks::entry "$id" "$event")"
    fi
    if [[ $'\n'"$wanted"$'\n' == *$'\n'"$event"$'\n'* ]]; then
      groups="$groups${groups:+,}$(core.harnesses.capabilities.hooks::record_entry "$id" "$event")"
    fi
    if [ -n "$groups" ]; then
      $squeezed || [ "$(framework.helpers.json::encoded "$document" ".hooks.$event")" != "[$groups]" ] || continue
      document=$(framework.helpers.json::set "$document" ".hooks.$event" "$(framework.helpers.json::pretty "[$groups]")" $format) || return 1
    elif [ "$(framework.helpers.json::encoded "$document" ".hooks.$event")" != null ]; then
      document=$(framework.helpers.json::delete "$document" ".hooks.$event" $format) || return 1
    fi
  done < <(printf '%s\n' "$dispatched" "$recorded" | awk 'NF && !seen[$0]++')
  [ "$mode" = on ] || [ "$(framework.helpers.json::encoded "$document" .hooks)" != "{}" ] \
    || document=$(framework.helpers.json::delete "$document" .hooks $format) || return 1
  printf '%s\n' "$document"
}
