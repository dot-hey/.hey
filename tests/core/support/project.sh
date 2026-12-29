# shellcheck shell=bash

# A project with dotHey in it, and the ways to run dotHey there. Each test has
# its own folder, SCRATCH, holding the project, its home, its cache, and its
# temporary files, so nothing a test does reaches another one or the machine.
# The tests run from this repository: what changes a project only ever gets a
# copy (project::check), and so does git (support/git).

SCRATCH=""
PROJECT=""
DOTHEY=""
OUTPUT=""
ERRORS=""
STATUS=0

# --- Kits: dotHey as the installer leaves it, ready to copy

# Every harness, as shipped.
kit::full() {
  cp -a "$SOURCE_DIR" "$1/.hey"
  cp "$1/.hey/.core/system/bin/entry" "$1/hey"
  DOTHEY="$1/.hey"
  settings
}

# dotHey reads every harness's data on each run, so tests that aren't about the
# other harnesses ship only the generic one (slim), which has no hooks, mod, or
# rules folder to link, or Claude Code too (claude).
kit::slim() {
  kit::only "$1" agents
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS" "$LINK_RULES"
}

kit::claude() {
  kit::only "$1" agents claude
}

# Those two with nothing doubled: for the tests of what the others double, and
# of what a person does from start to end.
kit::genuine() {
  kit::shipping "$1" agents
}

kit::genuine_claude() {
  kit::shipping "$1" agents claude
}

# The <harness…> only, with a few skills, and without what every run does before
# its own work: sealing each module, and looking up the timezone, the
# migrations left, and the owners whose commands go unprefixed.
kit::only() {
  kit::shipping "$@"
  stub hey::seal_functions hey::use_timezone kernel::pending_migrations
  no_unprefixed_owners
  few_skills
}

kit::shipping() {
  local place="$1" harness
  shift
  kit::full "$place"
  for harness in "$DOTHEY"/.core/harnesses/*/; do
    harness="${harness%/}"
    case " $* capabilities " in
      *" ${harness##*/} "*) ;;
      *) rm -rf -- "$harness" ;;
    esac
  done
}

# --- Projects

project::scratch() {
  SCRATCH=$(bashunit::temp_dir dothey) && SCRATCH=$(cd -P -- "${SCRATCH:?}" && pwd)
  project::check "$SCRATCH"
  mkdir -p "$SCRATCH/home" "$SCRATCH/tmp"
  export HOME="$SCRATCH/home" TMPDIR="$SCRATCH/tmp" XDG_CACHE_HOME="$SCRATCH/cache"
  unset XDG_CONFIG_HOME ZDOTDIR
}

# The project last checked, which each run need not check again.
CHECKED=""

# Stops the test unless <folder> is inside the run's, never this repository.
project::check() {
  local place
  [ -z "$1" ] || [ "$1" != "$CHECKED" ] || [ -L "$1" ] || return 0
  place=$([ -n "$1" ] && cd -P -- "$1" 2>/dev/null && pwd) || place=""
  # The run's copy of the repository sits in its folder, and is no project
  case "$place/" in "$REPOSITORY_DIR"/*) ;; "$TESTS_RUN_DIR"/*) return 0 ;; esac
  printf 'the test has no project of its own (%s)\n' "${1:-no folder}" >&2
  bashunit::fail "the test has no project of its own (${1:-no folder})"
  exit 1
}

project::at() {
  project::check "$1"
  CHECKED="$1"
  PROJECT="$1"
  DOTHEY="$PROJECT/.hey"
}

# A new project of the test's own, with the <kit> (slim, claude, or full).
project::new() {
  project::scratch
  once "kit-${1:-slim}" "kit::${1:-slim}"
  cp -a "$ONCE" "$SCRATCH/project"
  project::at "$SCRATCH/project"
}

# A project shared by every test that only reads it: for code that takes what
# it works on as arguments. Files of the test's own go in SCRATCH.
project::shared() {
  project::scratch
  once "kit-${1:-slim}" "kit::${1:-slim}"
  project::at "$ONCE"
}

# --- Scenarios: scenario::<name> brings a project to a state with dotHey's
# own commands, once per run. The last command is what its tests are about:
# its status and output are kept for them to assert.

scenario::build() {
  local place="$1"
  project::scratch
  once "kit-$SCENARIO_KIT" "kit::$SCENARIO_KIT"
  cp -a "$ONCE" "$place/project"
  project::at "$place/project"
  "scenario::$SCENARIO"
  printf '%s' "$OUTPUT" > "$place/output"
  printf '%s' "$ERRORS" > "$place/errors"
  printf '%s' "$STATUS" > "$place/status"
}

scenario::load() {
  SCENARIO="$1" SCENARIO_KIT="${2:-slim}"
  project::scratch
  once "scenario-$1-$SCENARIO_KIT" scenario::build
  OUTPUT=$(< "$ONCE/output")
  ERRORS=$(< "$ONCE/errors")
  STATUS=$(< "$ONCE/status")
}

# What scenario <name> led to, to look at only: it's shared.
outcome_of() {
  scenario::load "$@"
  project::at "$ONCE/project"
}

# A copy of where scenario <name> led, to go on from.
continue_from() {
  scenario::load "$@"
  [ "$STATUS" -eq 0 ] || bashunit::fail "scenario $1 ended with status $STATUS: $ERRORS"
  cp -a "$ONCE/project" "$SCRATCH/project"
  project::at "$SCRATCH/project"
}

# A step that isn't what the test is about, but has to work for it.
given() {
  "$@"
  [ "$STATUS" -ne 0 ] || return 0
  printf 'given %s: status %s\n%s\n%s\n' "$*" "$STATUS" "$OUTPUT" "$ERRORS" >&2
  bashunit::fail "given $*: status $STATUS: $ERRORS"
  exit 1
}

# --- Running

# Runs a command in the project, with nobody at a terminal, on the least any
# supported system has (no GNU-only command, no bash 4 builtin). Input comes
# from the file INPUT names, if any.
run() {
  project::check "$PROJECT"
  STATUS=0
  OUTPUT=$(
    cd "$PROJECT" && PATH="$PORTABLE_DIR:$PATH" BASH_ENV="$PORTABLE_DIR/bashenv" LC_ALL=C NO_COLOR=1 \
      HEY_INTERNAL_CALL="${HEY_INTERNAL_CALL-1}" "$@" 2> "$SCRATCH/stderr" < "${INPUT:-/dev/null}"
  ) || STATUS=$?
  ERRORS=$(< "$SCRATCH/stderr")
  # A call to something that no longer exists fails too: never let it pass
  # for the refusal a test expects.
  case "$ERRORS" in
    *"Unknown dotHey module"* | *": command not found"*) [ -n "${UNKNOWN_IS_EXPECTED-}" ] || bashunit::fail "the test calls what doesn't exist: $ERRORS" ;;
  esac
}

# bash hey, as dotHey itself calls it (so -y applies without a terminal);
# with HEY_INTERNAL_CALL="", as anyone else does.
hey() {
  run bash ./hey "$@"
}

# Runs <code> in dotHey's runtime, the arguments after it as $1, $2, ...
core() {
  local code="$1"
  shift
  run bash -c ". '$DOTHEY/.core/system/boot.sh'; set -euo pipefail; $code" core "$@"
}

# --- What a project holds

# Writes .hey/hey.json as the installer leaves it (every migration applied),
# every feature flag on unless the members given set featureFlags, plus those
# members, e.g. '"tasks": {"service": "file"}'.
settings() {
  local flags
  flags=$(jq -c '.featureFlags | map_values(true)' "$SOURCE_DIR/.core/hey.defaults.json")
  case "${1-}" in
    *'"featureFlags"'*) flags="" ;;
  esac
  printf '{"state": {"version": "", "commit": "", "isReady": false, "migrations": %s}%s%s}\n' \
    "$(shipped_migrations)" "${flags:+, \"featureFlags\": $flags}" "${1:+, $1}" > "$DOTHEY/hey.json"
}

# Every migration dotHey ships, as a JSON list.
shipped_migrations() {
  local file list=""
  for file in "$SOURCE_DIR"/.core/system/migrations/*.sh; do
    [ -f "$file" ] || continue
    file="${file##*/}"
    list="$list${list:+, }\"${file%.sh}\""
  done
  printf '[%s]' "$list"
}

# Changes .hey/hey.json with the jq <filter>, as its user does by hand.
edit_settings() {
  jq "$1" "$DOTHEY/hey.json" > "$SCRATCH/edited.json" && cp "$SCRATCH/edited.json" "$DOTHEY/hey.json"
}

# Sets the general links to "<kind>:<origin>-><destination>[-><destination>…]"
# entries (kind link, append, or skip), the rest of the settings as new.
links() {
  settings "\"links\": $(printf '%s\n' "$@" | links::json)"
}

# Those entries, one per line on stdin, as dotHey lays a map out.
links::json() {
  jq -Rnc '
    [inputs | select(. != "") | capture("^(?<kind>[a-z]+):(?<rest>.*)$") | {kind, parts: (.rest | split("->"))}] as $entries
    | def group($kind): $entries | map(select(.kind == $kind) | {(.parts[0]): .parts[1:]}) | add // {};
      group("link") + {append: group("append"), skip: group("skip"), inactive: {}}'
}

# What <filter> gives for the JSON <text>, one compact result per line and
# strings raw; nothing for null.
json() {
  printf '%s' "$2" | jq -rc "$1 | select(. != null)"
}

# json, on a file.
json_in() {
  jq -rc "$1 | select(. != null)" "$2"
}

# json, on .hey/hey.json.
setting() {
  json_in "$1" "$DOTHEY/hey.json"
}

# Lines on stdin as one line, sorted with --sorted.
joined() {
  if [ "${1-}" = --sorted ]; then LC_ALL=C sort | paste -sd ' ' -; else paste -sd ' ' -; fi
}

# A skill the project already has, as a real directory.
own_skill() {
  mkdir -p "$PROJECT/$1"
  printf -- '---\nname: %s\ndescription: Own.\n---\n' "${1##*/}" > "$PROJECT/$1/SKILL.md"
}

OWN_LINE="Keep this line."

# The project's own instructions file, holding OWN_LINE.
own_instructions() {
  mkdir -p "$(dirname -- "$PROJECT/$1")"
  printf '# Ours\n\n%s\n' "$OWN_LINE" > "$PROJECT/$1"
}

# The task <id> titled <title>, <status>, as the file service keeps it.
task_file() {
  mkdir -p "$DOTHEY/Tasks"
  printf -- '---\ntitle: %s\nstatus: %s\ncreated: 2026-01-01 10:00:00\nupdated: 2026-01-01 10:00:00\n---\n\n## Description\n%s\n' \
    "$2" "$3" "${4:-Something to do.}" > "$DOTHEY/Tasks/$1--$(tr '[:upper:] ' '[:lower:]-' <<< "$2").md"
}

# Runs migration <name> alone, whatever is recorded.
migration() {
  core '. "$MIGRATIONS_DIR/$1.sh"; migrate' "$1"
}

# An agent dotHey owns, in its format: <name> [<description>] [<body>].
owned_agent() {
  mkdir -p "$DOTHEY/Agents"
  printf -- '---\nname: %s\ndescription: %s\ntools: Read, Grep\n---\n\n%s\n' "$1" "${2:-Reviews changes.}" "${3:-You review code.}" > "$DOTHEY/Agents/$1.md"
}

# A migration still to run: <name> with <body> as migrate().
pending_migration() {
  printf '#!/usr/bin/env bash\n\nDESCRIPTION="Sample."\n\nmigrate() {\n  %s\n}\n' "$2" > "$DOTHEY/.core/system/migrations/$1.sh"
}

# git in <directory>, whoever runs the tests.
git_in() {
  git -C "$1" -c user.name=t -c user.email=t@example.test -c commit.gpgsign=false "${@:2}"
}

# Commits everything in <directory>, made a repository if it isn't one;
# prints the commit.
commit_all() {
  [ -e "$1/.git" ] || git init -q -b main "$1"
  git_in "$1" add -A && git_in "$1" commit -qm "${2:-one}" && git_in "$1" rev-parse HEAD
}

# A secret-shaped value made at run time, so no token-like literal sits in the
# source: <count> times "F4k3".
fake_secret() {
  printf 'F4k3%.0s' $(seq 1 "${1:-5}")
}

# The permissions of <path>, as ls prints them (stat differs between systems).
mode_of() {
  # shellcheck disable=SC2012
  ls -ld "$1" | cut -c 1-10
}
