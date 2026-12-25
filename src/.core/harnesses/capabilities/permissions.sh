# shellcheck shell=bash

# Permissions: ask rules for the plugins' commands in a harness's settings
# file, so a plugin's command never runs unasked (d001). dotHey grants nothing:
# it writes no allow rule, and its own commands ask until the person allows
# them. One rule per command, by every name it answers to. Link keeps no
# record, so an ask rule in the harness's shape that names no command of
# dotHey's own is dotHey's: the person's rules on dotHey's commands, and every
# other rule, stay as they are. Data: .permissions {rule (with {command})};
# the rules go in .hooks.file, under permissions.ask.

hey::use framework.helpers.json core.harnesses.harness

PERMISSIONS_COMMAND_PLACEHOLDER="{command}"
PERMISSIONS_COMMAND_NAME='^[a-z0-9-]+(:[a-z0-9-]+)*$'

# The plugins' commands, one name per line: each as bash hey lists it, and as
# <owner>:<command> too when its owner runs unprefixed.
core.harnesses.capabilities.permissions::commands() {
  local name file relative owner command
  while IFS='|' read -r name file; do
    case "$file" in "$PLUGINS_DIR"/*) ;; *) continue ;; esac
    printf '%s\n' "$name"
    relative="${file#"$PLUGINS_DIR"/}"
    owner="${relative%%/*}"
    command="${relative#*/*/"$MODULE_COMMANDS_DIR"/}"
    command="${command%.sh}"
    printf '%s\n' "$owner:${command//\//:}"
  done < <(kernel::commands) | awk '!seen[$0]++'
}

# The rules of <id> for those commands, each a JSON string.
core.harnesses.capabilities.permissions::rules() {
  local id="$1" rule name
  rule=$(core.harnesses.harness::data "$id" .permissions.rule)
  [ -n "$rule" ] || return 0
  while IFS= read -r name; do
    printf '"%s"\n' "${rule//"$PERMISSIONS_COMMAND_PLACEHOLDER"/$name}"
  done < <(core.harnesses.capabilities.permissions::commands)
}

# Whether <rule>, a JSON string, is one of dotHey's for <id>: in its shape,
# naming a command whose first part isn't one of dotHey's own (<reserved>,
# one name per line).
core.harnesses.capabilities.permissions::is_own() {
  local rule="$1" shape="$2" reserved="$3" prefix suffix name
  prefix="\"${shape%%"$PERMISSIONS_COMMAND_PLACEHOLDER"*}"
  suffix="${shape#*"$PERMISSIONS_COMMAND_PLACEHOLDER"}\""
  case "$rule" in "$prefix"*"$suffix") ;; *) return 1 ;; esac
  name="${rule#"$prefix"}"
  name="${name%"$suffix"}"
  [[ "$name" =~ $PERMISSIONS_COMMAND_NAME ]] || return 1
  ! grep -qxF -- "${name%%:*}" <<< "$reserved"
}

# <rules>, JSON strings one per line, without dotHey's for <id>.
core.harnesses.capabilities.permissions::others() {
  local id="$1" rules="$2" shape reserved rule
  shape=$(core.harnesses.harness::data "$id" .permissions.rule)
  reserved=$(kernel::reserved_names)
  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    [ -n "$shape" ] && core.harnesses.capabilities.permissions::is_own "$rule" "$shape" "$reserved" && continue
    printf '%s\n' "$rule"
  done <<< "$rules"
}

# <document> with dotHey's rules for <id> in (on) or out (off), the rest as
# written; fails on a document that isn't JSON, or whose permissions or ask
# have another shape. Pretty when <document> is new (empty).
core.harnesses.capabilities.permissions::merge() {
  local id="$1" document="$2" mode="$3" format=--keep-format before rules
  [ -n "$document" ] || { document="{}"; format=""; }
  case "$(framework.helpers.json::encoded "$document" .permissions)" in "{"* | null) ;; *) return 1 ;; esac
  case "$(framework.helpers.json::encoded "$document" .permissions.ask)" in "["* | null) ;; *) return 1 ;; esac
  before=$(framework.helpers.json::encoded "$document" '.permissions.ask[]')
  rules=$(core.harnesses.capabilities.permissions::others "$id" "$before")
  [ "$mode" = off ] || rules=$(printf '%s\n' "$rules" "$(core.harnesses.capabilities.permissions::rules "$id")" | sed '/^$/d')
  [ "$rules" != "$before" ] || { printf '%s\n' "$document"; return 0; }
  if [ -n "$rules" ]; then
    [ "$(framework.helpers.json::encoded "$document" .permissions)" != null ] \
      || document=$(framework.helpers.json::set "$document" .permissions '{}' $format) || return 1
    document=$(framework.helpers.json::set "$document" .permissions.ask "$(core.harnesses.capabilities.permissions::list "$rules")" $format) || return 1
  else
    document=$(framework.helpers.json::delete "$document" .permissions.ask $format) || return 1
    [ "$(framework.helpers.json::encoded "$document" .permissions)" != "{}" ] \
      || document=$(framework.helpers.json::delete "$document" .permissions $format) || return 1
  fi
  printf '%s\n' "$document"
}

# <rules>, JSON strings one per line, as a list with a line for each, so a
# change to one is a line in the project's diff.
core.harnesses.capabilities.permissions::list() {
  printf '%s\n' "$1" | awk 'BEGIN { printf "[" } { printf "%s\n  %s", (NR > 1 ? "," : ""), $0 } END { printf "\n]" }'
}
