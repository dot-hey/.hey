# shellcheck shell=bash

# Hooks: dotHey's dispatcher entries in a harness's settings file, one per
# event, each running bash hey hooks:run (d003). Merged with what the file
# holds, never replacing it; dotHey's entries are the groups whose command
# runs hooks:run, so nothing records them. Data: .hooks {file, command (with
# {event}), events[], blocking[] (the events whose hook fails closed), parts
# {<event>: <n>} (an event whose answer comes in <n> hooks, each run with
# --part, for a harness that caps one hook's answer)}.

hey::use framework.helpers.json core.harnesses.harness

HOOKS_MARK="hooks:run"

# The project path of <id>'s settings file, or nothing when it declares none.
core.harnesses.capabilities.hooks::file() {
  local path
  path=$(core.harnesses.harness::data "$1" .hooks.file) && [ -n "$path" ] || return 1
  core.harnesses.harness::project_path "$path"
}

# dotHey's matcher group for <id>'s <event>, compact JSON.
core.harnesses.capabilities.hooks::entry() {
  local id="$1" event="$2" command failure="" parts part=1 hooks="" suffix=""
  command=$(core.harnesses.harness::data "$id" .hooks.command)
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

# <document> with dotHey's entries for <id> in (on) or out (off), the rest
# as written; fails on a document that isn't JSON. Pretty when <document>
# is new (empty).
core.harnesses.capabilities.hooks::merge() {
  local id="$1" document="$2" mode="$3" event groups format=--keep-format
  [ -n "$document" ] || { document="{}"; format=""; }
  [ -n "$(framework.helpers.json::encoded "$document" .)" ] || return 1
  [ "$mode" = off ] || [ "$(framework.helpers.json::encoded "$document" .hooks)" != null ] \
    || document=$(framework.helpers.json::set "$document" .hooks '{}' $format) || return 1
  while IFS= read -r event; do
    groups=$(framework.helpers.json::encoded "$document" ".hooks.${event}[]" | grep -vF -- "$HOOKS_MARK" | paste -sd, -)
    [ "$mode" = off ] || groups="$groups${groups:+,}$(core.harnesses.capabilities.hooks::entry "$id" "$event")"
    if [ -n "$groups" ]; then
      document=$(framework.helpers.json::set "$document" ".hooks.$event" "[$groups]" $format) || return 1
    elif [ "$(framework.helpers.json::encoded "$document" ".hooks.$event")" != null ]; then
      document=$(framework.helpers.json::delete "$document" ".hooks.$event" $format) || return 1
    fi
  done < <(core.harnesses.harness::data "$id" '.hooks.events[]')
  [ "$mode" = on ] || [ "$(framework.helpers.json::encoded "$document" .hooks)" != "{}" ] \
    || document=$(framework.helpers.json::delete "$document" .hooks $format) || return 1
  printf '%s\n' "$document"
}
