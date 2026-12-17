# shellcheck shell=bash

# remoteExec: no remote script runs straight in a shell or interpreter
# (curl | sh and its common forms). Best effort: a shell can always hide more.

REMOTE_EXEC_SHELL='(sudo[[:space:]]+)?((ba|z|da|k|fi)?sh|python[0-9.]*|perl|ruby|node)([[:space:]]|$)'
REMOTE_EXEC_PATTERNS=(
  "(curl|wget)[^|;&]*\|[[:space:]]*$REMOTE_EXEC_SHELL"
  "base64[[:space:]]+(-d|-D|--decode)[^|;&]*\|[[:space:]]*$REMOTE_EXEC_SHELL"
  '((ba|z|da|k)?sh|source|\.)[[:space:]]+<\([[:space:]]*(curl|wget)'
  'eval[[:space:]]+\$\([[:space:]]*(curl|wget)'
)

core.guarantees.guards.remote-exec::check() {
  local command pattern
  command=$(core.guarantees.dispatch::unquoted "$GUARANTEE_COMMAND")
  [ -n "$command" ] || return 0
  for pattern in "${REMOTE_EXEC_PATTERNS[@]}"; do
    ! [[ "$command" =~ $pattern ]] \
      || core.guarantees.dispatch::deny HEY-G-REMOTEEXEC || return 1
  done
}
