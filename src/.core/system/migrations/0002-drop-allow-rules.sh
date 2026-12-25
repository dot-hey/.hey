#!/usr/bin/env bash

DESCRIPTION="Take out the allow rules earlier releases wrote for dotHey's own commands, so none runs unasked until you allow it."

hey::use framework.helpers.json framework.helpers.fs core.harnesses.harness core.harnesses.capabilities.hooks core.harnesses.capabilities.permissions

# The commands earlier releases allowed: dotHey's own, listed or for agents,
# never one that needs a person's permission.
former_commands() {
  local name file
  while IFS='|' read -r name file; do
    ! grep -q '^NEEDS_PERMISSION=true$' "$file" || continue
    ! kernel::is_hidden "$file" || grep -q '^FOR_AGENTS=true$' "$file" || continue
    printf '%s\n' "$name"
  done < <(kernel::core_commands --all)
}

# The allow rules earlier releases wrote for <id>, each a JSON string.
former_rules() {
  local rule name
  rule=$(core.harnesses.harness::data "$1" .permissions.rule)
  [ -n "$rule" ] || return 0
  while IFS= read -r name; do
    printf '"%s"\n' "${rule//"$PERMISSIONS_COMMAND_PLACEHOLDER"/$name}"
  done < <(former_commands)
}

# <document> without <id>'s former allow rules; an allow or permissions left
# empty goes too. Fails on a document that isn't JSON or of another shape.
without_former_rules() {
  local id="$1" document="$2" before kept
  case "$(framework.helpers.json::encoded "$document" .permissions.allow)" in "["*) ;; *) return 1 ;; esac
  before=$(framework.helpers.json::encoded "$document" '.permissions.allow[]')
  kept=$(grep -vxF -f <(former_rules "$id") <<< "$before" || true)
  [ "$kept" != "$before" ] || return 1
  if [ -n "$kept" ]; then
    framework.helpers.json::set "$document" .permissions.allow "$(core.harnesses.capabilities.permissions::list "$kept")" --keep-format
    return
  fi
  document=$(framework.helpers.json::delete "$document" .permissions.allow --keep-format) || return 1
  [ "$(framework.helpers.json::encoded "$document" .permissions)" != "{}" ] \
    || document=$(framework.helpers.json::delete "$document" .permissions --keep-format) || return 1
  printf '%s\n' "$document"
}

# Each harness's settings file that holds former rules, rewritten without
# them; any other is left as it is.
migrate() {
  local id path document
  while IFS= read -r id; do
    core.harnesses.harness::declares "$id" permissions && path=$(core.harnesses.capabilities.hooks::file "$id") || continue
    [ -f "$path" ] || continue
    document=$(without_former_rules "$id" "$(cat -- "$path")") || continue
    printf '%s\n' "$document" | framework.helpers.fs::write "$path" || return 1
  done < <(core.harnesses.harness::ids)
}
