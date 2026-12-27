# shellcheck shell=bash

# dotHey's skills where the harness loads them (f013): through the harness's
# mod while it's loaded and active, linked in the harness's skills folder
# whenever it isn't. The harness's session start and the mod's beat both
# settle it, so neither needs to come first; link runs only when where the
# skills are differs from where they should be, and anything unsure links
# them (a skill listed twice beats one missing). In, GUARANTEE_HARNESS and
# GUARANTEE_SESSION.

hey::use framework.helpers.json core.harnesses.capabilities.mod

GUARANTEE_MOD_LOCK="lock"
GUARANTEE_MOD_TRIES=100
GUARANTEE_MOD_STALE_MINUTES=1

# The harness's hook started the session.
core.guarantees.mod::started() {
  core.harnesses.capabilities.mod::started "$GUARANTEE_HARNESS" "$GUARANTEE_SESSION" || true
  core.guarantees.mod::settle
}

# The mod loaded for the session.
core.guarantees.mod::beat() {
  core.harnesses.capabilities.mod::beat "$GUARANTEE_HARNESS" "$GUARANTEE_SESSION" || true
  core.guarantees.mod::settle
}

# Runs link when the skills aren't where the mod's state says, for a harness
# setup chose whose mod carries them.
core.guarantees.mod::settle() {
  local id="$GUARANTEE_HARNESS" wanted="$MOD_LINKED"
  core.guarantees.mod::is_chosen "$id" || return 0
  [ -n "$(core.harnesses.capabilities.mod::skills_dir "$id")" ] || return 0
  ! core.harnesses.capabilities.mod::is_active "$id" || wanted="$MOD_THROUGH_MOD"
  [ "$(core.harnesses.capabilities.mod::applied "$id")" != "$wanted" ] || return 0
  core.guarantees.mod::lock "$id" || return 0
  hey::call link -y < /dev/null > /dev/null 2>&1 || true
  core.guarantees.mod::unlock "$id"
}

core.guarantees.mod::is_chosen() {
  local chosen
  chosen=$(hey::state setup.harnesses "[]" 2>/dev/null) || return 1
  framework.helpers.json::values "$chosen" '.[]' | grep -qxF -- "$1"
}

# One link at a time per harness, as a session's start and its mod's beat
# come together; a lock left behind is taken over.
core.guarantees.mod::lock() {
  local directory tries=0
  directory=$(core.harnesses.capabilities.mod::state_dir "$1")
  mkdir -p -- "$directory" 2>/dev/null || return 0
  until mkdir -- "$directory/$GUARANTEE_MOD_LOCK" 2>/dev/null; do
    tries=$((tries + 1))
    if [ "$tries" -gt "$GUARANTEE_MOD_TRIES" ]; then
      [ -n "$(find "$directory/$GUARANTEE_MOD_LOCK" -maxdepth 0 -mmin +"$GUARANTEE_MOD_STALE_MINUTES" 2>/dev/null)" ] || return 1
      rmdir -- "$directory/$GUARANTEE_MOD_LOCK" 2>/dev/null || return 1
      tries=0
    fi
    sleep 0.1
  done
}

core.guarantees.mod::unlock() {
  rmdir -- "$(core.harnesses.capabilities.mod::state_dir "$1")/$GUARANTEE_MOD_LOCK" 2>/dev/null || true
}
