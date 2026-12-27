# shellcheck shell=bash

# coreIntegrity, a guarantee that can't be switched off: the model never
# changes dotHey's core, takes dotHey's entries out of the harness's settings,
# or changes the guards in hey.json. What a call says it writes is refused
# here, before it runs; what a program changes on its own is found and put
# back right after (protection.sh).

hey::use core.guarantees.calls core.guarantees.protection core.guarantees.documents

core.guarantees.guards.core-integrity::check() {
  local path real before after kind
  if core.guarantees.dispatch::writes; then
    while IFS= read -r path && IFS= read -r real; do
      core.guarantees.guards.core-integrity::allows O "$path" "$real" || { core.guarantees.dispatch::deny HEY-G-CORE; return 1; }
      kind=$(core.guarantees.documents::kind "$real")
      [ -n "$kind" ] || continue
      before=$(cat -- "$real" 2>/dev/null) || before=""
      after=$(core.guarantees.dispatch::after "$before")
      core.guarantees.documents::keeps "$kind" "$before" "$after" \
        || { core.guarantees.dispatch::deny "$(core.guarantees.documents::code "$kind")"; return 1; }
    done < <(core.guarantees.calls::files)
  fi
  core.guarantees.calls::each_path core.guarantees.guards.core-integrity::allows || core.guarantees.dispatch::deny HEY-G-CORE
}

# Whether a call may use <path> so: it never writes into the core, the hey
# entry that runs it, or what watches over them, nor removes a folder that
# holds them.
core.guarantees.guards.core-integrity::allows() {
  local use="$1" path="$2" real="$3" guarded
  case "$use" in O | X) ;; *) return 0 ;; esac
  [[ "/$path/" != *"$CALLS_UNKNOWN"*"/$DOTHEY_NAME/${CORE_DIR##*/}/"* ]] || return 1
  for guarded in "$CORE_DIR" "$ENTRY_FILE" "$PROTECTION_STATE"; do
    ! framework.helpers.fs::is_inside "$real" "$guarded" || return 1
    [ "$use" != X ] || ! framework.helpers.fs::is_inside "$guarded" "$real" || return 1
  done
}
