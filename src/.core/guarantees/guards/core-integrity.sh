# shellcheck shell=bash

# coreIntegrity, a guarantee that can't be switched off: the model never
# changes dotHey's core, takes dotHey's entries out of the harness's settings,
# or changes the guards in hey.json. dotHey's own commands (bash hey …) do
# their work as usual.

hey::use framework.helpers.json

CORE_INTEGRITY_WRITES='(^|[[:space:];&|(])(rm|mv|cp|ln|chmod|chown|truncate|install|rsync|touch|mkdir|rmdir|unlink|dd|tee)[[:space:]]|sed[[:space:]]+(-[A-Za-z]*i|--in-place)|perl[[:space:]]+-[A-Za-z]*i'
CORE_INTEGRITY_HEY='^[[:space:]]*(bash[[:space:]]+)?(\./)?hey([[:space:]][^;&|<>`$()]*)?$'

core.guarantees.guards.core-integrity::check() {
  local path core="$DOTHEY_ROOT/.core"
  if core.guarantees.dispatch::writes; then
    while IFS= read -r path; do
      case "$path/" in
        "$core"/*) core.guarantees.dispatch::deny HEY-G-CORE || return 1 ;;
      esac
      [ "$path" != "$GUARANTEE_SETTINGS_FILE" ] || core.guarantees.guards.core-integrity::settings || return 1
      [ "$path" != "$SETTINGS_FILE" ] || core.guarantees.guards.core-integrity::guards || return 1
    done < <(core.guarantees.dispatch::paths)
  fi
  core.guarantees.guards.core-integrity::shell
}

# A shell command that writes into the core, or touches hey.json's guards,
# unless it's a plain bash hey command.
core.guarantees.guards.core-integrity::shell() {
  local command core_pattern redirect
  command=$(core.guarantees.dispatch::unquoted "$GUARANTEE_COMMAND")
  [ -n "$command" ] && ! [[ "$command" =~ $CORE_INTEGRITY_HEY ]] || return 0
  core_pattern=$(printf '%s' "$(hey::relative "$DOTHEY_ROOT")/.core" | sed 's/[.[\*^$/]/\\&/g')
  redirect=">[[:space:]]*[^[:space:]&]*$core_pattern"
  if [[ "$command" =~ $core_pattern ]] && { [[ "$command" =~ $CORE_INTEGRITY_WRITES ]] || [[ "$command" =~ $redirect ]]; }; then
    core.guarantees.dispatch::deny HEY-G-CORE || return 1
  fi
  if [[ "$command" == *"${SETTINGS_FILE##*/}"* ]] && [[ "$command" == *guards* ]] && { [[ "$command" =~ $CORE_INTEGRITY_WRITES ]] || [[ "$command" == *">"* ]]; }; then
    core.guarantees.dispatch::deny HEY-G-GUARDS || return 1
  fi
}

# The file as the call would leave it: a Write's content, or an edit's first
# match replaced.
core.guarantees.guards.core-integrity::after() {
  local current
  if [ "$GUARANTEE_TOOL" = Write ]; then
    printf '%s' "$GUARANTEE_CONTENT"
    return 0
  fi
  current=$(cat -- "$1" 2>/dev/null) || current=""
  printf '%s' "${current/"$GUARANTEE_OLD"/"$GUARANTEE_NEW"}"
}

# The harness's settings keep every dispatcher entry dotHey registered.
core.guarantees.guards.core-integrity::settings() {
  local before after
  before=$(grep -o 'hooks:run' "$GUARANTEE_SETTINGS_FILE" 2>/dev/null | wc -l | tr -d ' ')
  after=$(core.guarantees.guards.core-integrity::after "$GUARANTEE_SETTINGS_FILE" | grep -o 'hooks:run' | wc -l | tr -d ' ')
  [ "$after" -ge "$before" ] \
    || core.guarantees.dispatch::deny HEY-G-CORE
}

# hey.json keeps its guards as they are.
core.guarantees.guards.core-integrity::guards() {
  local before after
  before=$(framework.helpers.json::encoded "$(cat -- "$SETTINGS_FILE" 2>/dev/null)" .guards)
  after=$(framework.helpers.json::encoded "$(core.guarantees.guards.core-integrity::after "$SETTINGS_FILE")" .guards)
  [ "$after" = "$before" ] \
    || core.guarantees.dispatch::deny HEY-G-GUARDS
}
