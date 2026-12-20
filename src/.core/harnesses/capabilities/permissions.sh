# shellcheck shell=bash

# Permissions: allow rules for dotHey's own commands in a harness's settings
# file, so they run without asking (d001). One rule per command, its name
# whole: a plugin's commands are third-party code, and a rule on bash hey
# itself would cover them. The person's rules stay as they are, and theirs that
# ask or deny win, as the harness checks those first. Data: .permissions
# {rule (with {command})}; the rules go in .hooks.file, under
# permissions.allow.

hey::use framework.helpers.json core.harnesses.harness

# dotHey's commands that run without asking, one per line: the listed ones, and
# the hidden ones agents are told to run (FOR_AGENTS=true); never one that
# reaches beyond the project (NEEDS_PERMISSION=true). With --all, those of the
# modules a feature flag turns off too.
core.harnesses.capabilities.permissions::commands() {
  local name file
  while IFS='|' read -r name file; do
    ! grep -q '^NEEDS_PERMISSION=true$' "$file" || continue
    ! kernel::is_hidden "$file" || grep -q '^FOR_AGENTS=true$' "$file" || continue
    printf '%s\n' "$name"
  done < <(kernel::core_commands "$@")
}

# The rules of <id> for those commands, each a JSON string.
core.harnesses.capabilities.permissions::rules() {
  local id="$1" rule name
  shift
  rule=$(core.harnesses.harness::data "$id" .permissions.rule)
  [ -n "$rule" ] || return 0
  while IFS= read -r name; do
    printf '"%s"\n' "${rule//\{command\}/$name}"
  done < <(core.harnesses.capabilities.permissions::commands "$@")
}

# <document> with dotHey's rules for <id> in (on) or out (off), the rest as
# written; fails on a document that isn't JSON, or whose permissions have
# another shape. Pretty when <document> is new (empty).
core.harnesses.capabilities.permissions::merge() {
  local id="$1" document="$2" mode="$3" format=--keep-format before kept rules
  [ -n "$document" ] || { document="{}"; format=""; }
  case "$(framework.helpers.json::encoded "$document" .permissions)" in "{"* | null) ;; *) return 1 ;; esac
  case "$(framework.helpers.json::encoded "$document" .permissions.allow)" in "["* | null) ;; *) return 1 ;; esac
  before=$(framework.helpers.json::encoded "$document" '.permissions.allow[]')
  kept=$(grep -vxF -f <(core.harnesses.capabilities.permissions::rules "$id" --all) <<< "$before" || true)
  rules="$kept"
  [ "$mode" = off ] || rules=$(printf '%s\n' "$kept" "$(core.harnesses.capabilities.permissions::rules "$id")" | sed '/^$/d')
  if [ "$rules" != "$before" ]; then
    if [ -n "$rules" ]; then
      [ "$(framework.helpers.json::encoded "$document" .permissions)" != null ] \
        || document=$(framework.helpers.json::set "$document" .permissions '{}' $format) || return 1
      document=$(framework.helpers.json::set "$document" .permissions.allow "$(core.harnesses.capabilities.permissions::list "$rules")" $format) || return 1
    else
      document=$(framework.helpers.json::delete "$document" .permissions.allow $format) || return 1
      [ "$(framework.helpers.json::encoded "$document" .permissions)" != "{}" ] \
        || document=$(framework.helpers.json::delete "$document" .permissions $format) || return 1
    fi
  fi
  printf '%s\n' "$document"
}

# <rules>, JSON strings one per line, as a list with a line for each, so a
# change to one is a line in the project's diff.
core.harnesses.capabilities.permissions::list() {
  printf '%s\n' "$1" | awk 'BEGIN { printf "[" } { printf "%s\n  %s", (NR > 1 ? "," : ""), $0 } END { printf "\n]" }'
}
