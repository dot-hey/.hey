# shellcheck shell=bash

# Mod: the harness's own plugin (.core/harnesses/<id>/plugin/), linked where
# the harness loads it without an install (for Claude Code, a @skills-dir
# plugin). Data: .mod, the path it's linked as; .modSkills, the folder inside
# the plugin where it carries dotHey's skills, when it does (f013).
#
# Whether the mod is loaded and active is told by a heartbeat kept in dotHey's
# cache, outside the project, per project and harness: the session the
# harness's SessionStart hook started, and the session the mod beat for once
# it loaded. Only a mod that loaded can beat, so whatever turned it off, the
# beat is missing; and one from an earlier session never matches.

hey::use core.harnesses.harness

MOD_PLUGIN="plugin"
MOD_STARTED="session"
MOD_BEAT="beat"
MOD_APPLIED="applied"
# Where link last put dotHey's skills: through the mod, or linked.
MOD_THROUGH_MOD="mod"
MOD_LINKED="links"
# A session id as harnesses make them: no path, no shell, no space.
MOD_SESSION_PATTERN='^[A-Za-z0-9_-]{1,128}$'

core.harnesses.capabilities.mod::rows() {
  local path
  path=$(core.harnesses.harness::data "$1" .mod)
  [ -z "$path" ] || printf 'link\t@hey:.core/harnesses/%s/%s\t%s\n' "$1" "$MOD_PLUGIN" "$path"
}

core.harnesses.capabilities.mod::destinations() {
  core.harnesses.harness::data "$1" .mod
}

# The folder <id>'s mod carries dotHey's skills in; nothing when it carries
# none.
core.harnesses.capabilities.mod::skills_dir() {
  local folder
  folder=$(core.harnesses.harness::data "$1" .modSkills)
  [ -n "$folder" ] || return 0
  [ -n "$(core.harnesses.harness::data "$1" .mod)" ] || return 0
  printf '%s/%s/%s/%s\n' "$HARNESS_DIR" "$1" "$MOD_PLUGIN" "${folder%/}"
}

core.harnesses.capabilities.mod::valid_session() {
  [[ "${1-}" =~ $MOD_SESSION_PATTERN ]]
}

# Where <id>'s heartbeat is kept for this project.
core.harnesses.capabilities.mod::state_dir() {
  printf '%s/dothey/mod%s/%s\n' "${XDG_CACHE_HOME:-${HOME:-/nonexistent}/.cache}" "$BASE" "$1"
}

# Writes <value> as <id>'s <name>; fails when it can't.
core.harnesses.capabilities.mod::write() {
  local directory
  directory=$(core.harnesses.capabilities.mod::state_dir "$1")
  mkdir -p -- "$directory" 2>/dev/null || return 1
  printf '%s\n' "$3" > "$directory/$2" 2>/dev/null
}

# <id>'s <name>, or nothing.
core.harnesses.capabilities.mod::read() {
  local file
  file="$(core.harnesses.capabilities.mod::state_dir "$1")/$2"
  [ -f "$file" ] || return 0
  head -n 1 -- "$file" 2>/dev/null || true
}

# The harness's SessionStart hook started <session>; one that isn't valid
# leaves no session started, so no beat can match it.
core.harnesses.capabilities.mod::started() {
  if ! core.harnesses.capabilities.mod::valid_session "$2"; then
    rm -f -- "$(core.harnesses.capabilities.mod::state_dir "$1")/$MOD_STARTED" 2>/dev/null || true
    return 1
  fi
  core.harnesses.capabilities.mod::write "$1" "$MOD_STARTED" "$2"
}

# The mod loaded for <session>.
core.harnesses.capabilities.mod::beat() {
  core.harnesses.capabilities.mod::valid_session "$2" || return 1
  core.harnesses.capabilities.mod::write "$1" "$MOD_BEAT" "$2"
}

# Whether <id>'s mod beat for the session its hook started last.
core.harnesses.capabilities.mod::is_active() {
  local started beat
  started=$(core.harnesses.capabilities.mod::read "$1" "$MOD_STARTED")
  beat=$(core.harnesses.capabilities.mod::read "$1" "$MOD_BEAT")
  core.harnesses.capabilities.mod::valid_session "$started" || return 1
  [ "$started" = "$beat" ]
}

# What link last applied for <id>: mod (the skills through the mod) or links
# (in the harness's skills folder); nothing before it ever did.
core.harnesses.capabilities.mod::applied() {
  core.harnesses.capabilities.mod::read "$1" "$MOD_APPLIED"
}

core.harnesses.capabilities.mod::record_applied() {
  core.harnesses.capabilities.mod::write "$1" "$MOD_APPLIED" "$2"
}
