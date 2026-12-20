# shellcheck shell=bash

# The watch over what only the person and dotHey change, around the calls
# whose effects can't be told beforehand: started before each, settled after
# it, when a turn stops, and with the person's next message.

hey::use core.guarantees.codes core.guarantees.protection core.guarantees.documents

# The name of this call's mark: <session>.<call>, each made safe for a file.
core.guarantees.watch::mark() {
  printf '%s.%s\n' "$(core.guarantees.watch::safe "$GUARANTEE_SESSION")" "$(core.guarantees.watch::safe "$GUARANTEE_CALL")"
}

core.guarantees.watch::safe() {
  if [[ "$1" =~ ^[A-Za-z0-9_-]{1,128}$ ]]; then printf '%s\n' "$1"; else printf 'unnamed\n'; fi
}

# Starts watching the call; fails when it can't, or when what was kept since
# the session's first call is gone.
core.guarantees.watch::start() {
  local seen
  if seen=$(core.guarantees.dispatch::mark watched) && [ -e "$seen" ] && [ ! -d "$PROTECTION_STATE/$PROTECTION_COPY" ]; then
    return 1
  fi
  core.guarantees.documents::files | core.guarantees.protection::begin "$(core.guarantees.watch::mark)" "$GUARANTEE_BACKGROUND" || return 1
  [ -z "$seen" ] || : > "$seen" 2>/dev/null || true
}

# Puts back what changed without right, and says so. <scope>: call ends this
# call's watch; session, those of every call of the session that isn't still
# running in the background; none, nothing but the check.
core.guarantees.watch::settle() {
  local scope="$1" restored="" aside="" mark status=0
  core.guarantees.protection::has_calls || return 0
  core.guarantees.protection::lock || return 0
  core.guarantees.protection::settle_core || status=$?
  restored=$({
    cat -- "$PROTECTION_STATE/restored" 2>/dev/null || true
    core.guarantees.documents::settle
  } | sort -u | paste -sd, - | sed 's/,/, /g') || status=1
  [ ! -s "$PROTECTION_STATE/aside" ] || aside=$(cat -- "$PROTECTION_STATE/aside")
  rm -f -- "$PROTECTION_STATE/restored" "$PROTECTION_STATE/aside"
  # Nobody reads this check's answer, so the next one says it
  [ "$scope" != none ] || [ -z "$restored" ] || printf '%s\n' "$restored" > "$PROTECTION_STATE/restored"
  core.guarantees.protection::unlock
  if [ "$scope" = call ]; then
    mark="$PROTECTION_STATE/calls/$(core.guarantees.watch::mark)"
    [ -s "$mark" ] || rm -f -- "$mark"
  elif [ "$scope" = session ]; then
    for mark in "$PROTECTION_STATE/calls/$(core.guarantees.watch::safe "$GUARANTEE_SESSION")".*; do
      { [ -s "$mark" ] && $GUARANTEE_RUNNING; } || rm -f -- "$mark"
    done
  fi
  [ -n "$restored" ] || [ "$status" -ne 0 ] || return 0
  if [ "$status" -eq 0 ]; then
    GUARANTEE_NOTICE="$(core.guarantees.codes::line HEY-G-RESTORED) Put back: $restored.${aside:+ The changed files are in $aside.}"
  else
    GUARANTEE_NOTICE=$(core.guarantees.codes::line HEY-G-UNWATCHED)
  fi
  GUARANTEE_WARNINGS+=("$GUARANTEE_NOTICE")
}
