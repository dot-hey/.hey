#!/usr/bin/env bash
# shellcheck shell=bash

# Watches over dotHey's core while a tool call runs, as what a program does on
# its own can't be told from its command. Before the call, a copy of the core
# and of the protected settings files is kept outside the project; after it,
# what changed without right is put back from the copy, and the changed files
# are set aside for the person. A change has a right to stay when dotHey made
# it (the commands that declare WRITES_CORE) or when it came with a commit
# that wasn't made here since.
#
# The copy holds this file too, as <state>/check: the harness runs it after a
# call, so a call that breaks the core can't stop the core from coming back.
# It uses nothing of dotHey's until the core is whole again.

PROTECTION_COPY="core"
# What dotHey itself keeps changing inside the core.
PROTECTION_LIVE="metrics .tmp"
PROTECTION_LOCK_TRIES=100
PROTECTION_BASE=""
PROTECTION_DOTHEY=""
PROTECTION_CORE=""
PROTECTION_STATE=""

# Points the watch at <project> and its <dotHey folder>.
core.guarantees.protection::at() {
  PROTECTION_BASE="$1"
  PROTECTION_DOTHEY="$2"
  PROTECTION_CORE="$2/.core"
  PROTECTION_STATE="${XDG_CACHE_HOME:-${HOME:-/nonexistent}/.cache}/dothey/guard$1/.state"
}

# Makes one run at a time change the state; a lock left behind is taken over.
core.guarantees.protection::lock() {
  local tries=0
  until mkdir -- "$PROTECTION_STATE/lock" 2>/dev/null; do
    tries=$((tries + 1))
    if [ "$tries" -gt "$PROTECTION_LOCK_TRIES" ]; then
      [ -n "$(find "$PROTECTION_STATE/lock" -maxdepth 0 -mmin +1 2>/dev/null)" ] || return 1
      rmdir -- "$PROTECTION_STATE/lock" 2>/dev/null || return 1
      tries=0
    fi
    sleep 0.1
  done
}

core.guarantees.protection::unlock() {
  rmdir -- "$PROTECTION_STATE/lock" 2>/dev/null || true
}

core.guarantees.protection::has_calls() {
  local mark
  for mark in "$PROTECTION_STATE"/calls/*; do
    [ ! -e "$mark" ] || return 0
  done
  return 1
}

# --- The core

# The entries of <folder> the watch covers, one per line.
core.guarantees.protection::entries() {
  local entry
  for entry in "$1"/* "$1"/.[!.]*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    [[ " $PROTECTION_LIVE " == *" ${entry##*/} "* ]] || printf '%s\n' "${entry##*/}"
  done
}

# Whether <folder> holds just what <other> does, links included.
core.guarantees.protection::same_folder() {
  local line name
  [ -d "$1" ] && [ ! -L "$1" ] && [ -d "$2" ] || return 1
  # diff follows links, so where they lead is compared apart
  [ -z "$(find "$1" "$2" -type l 2>/dev/null)" ] \
    || [ "$(core.guarantees.protection::links "$1")" = "$(core.guarantees.protection::links "$2")" ] || return 1
  # Any difference but what dotHey itself keeps changing there
  while IFS= read -r line; do
    name="${line#Only in "$1": }"
    [ "$name" != "$line" ] && [[ " $PROTECTION_LIVE " == *" $name "* ]] || return 1
  done < <(LC_ALL=C diff -rq -- "$1" "$2" 2>&1)
}

# Each link in <folder> and where it leads.
core.guarantees.protection::links() {
  local link
  (cd -- "$1" && find . -type l | sort) | while IFS= read -r link; do
    printf '%s %s\n' "$link" "$(readlink "$1/$link")"
  done
}

# What the project's hey entry is, to tell a change: a link's target, a file's
# checksum (dotHey's wrapper), or none.
core.guarantees.protection::entry_link() {
  local entry="$PROTECTION_BASE/hey"
  if [ -L "$entry" ]; then
    printf 'link %s\n' "$(readlink "$entry")"
  elif [ -f "$entry" ]; then
    printf 'file %s\n' "$(cksum < "$entry")"
  else
    printf 'none\n'
  fi
}

core.guarantees.protection::same_core() {
  [ "$(core.guarantees.protection::entry_link)" = "$(cat -- "$PROTECTION_STATE/entry" 2>/dev/null)" ] \
    && core.guarantees.protection::same_folder "$PROTECTION_CORE" "$PROTECTION_STATE/$PROTECTION_COPY"
}

core.guarantees.protection::copy_core() {
  local entry fresh="$PROTECTION_STATE/$PROTECTION_COPY.new"
  rm -rf -- "$fresh" && mkdir -- "$fresh" || return 1
  while IFS= read -r entry; do
    cp -Rp -- "$PROTECTION_CORE/$entry" "$fresh/" || return 1
  done < <(core.guarantees.protection::entries "$PROTECTION_CORE")
  rm -rf -- "${PROTECTION_STATE:?}/$PROTECTION_COPY" && mv -- "$fresh" "$PROTECTION_STATE/$PROTECTION_COPY" || return 1
  core.guarantees.protection::entry_link > "$PROTECTION_STATE/entry"
  rm -f -- "$PROTECTION_STATE/entry.copy"
  [ ! -f "$PROTECTION_BASE/hey" ] && [ ! -L "$PROTECTION_BASE/hey" ] || cp -P -- "$PROTECTION_BASE/hey" "$PROTECTION_STATE/entry.copy"
}

# The core as the copy has it, what was in its place set aside.
core.guarantees.protection::restore_core() {
  local file source="$PROTECTION_STATE/$PROTECTION_COPY" target
  if [ -L "$PROTECTION_CORE" ] || { [ -e "$PROTECTION_CORE" ] && [ ! -d "$PROTECTION_CORE" ]; }; then
    core.guarantees.protection::set_aside "$PROTECTION_CORE"
    rm -f -- "$PROTECTION_CORE"
  fi
  mkdir -p -- "$PROTECTION_CORE" || return 1
  while IFS= read -r file; do
    target="$PROTECTION_CORE/$file"
    if [ -e "$source/$file" ] || [ -L "$source/$file" ]; then
      [ -d "$source/$file" ] && [ -d "$target" ] && [ ! -L "$target" ] && continue
    fi
    core.guarantees.protection::set_aside "$target"
    rm -rf -- "$target"
  done < <(core.guarantees.protection::differing)
  while IFS= read -r file; do
    [ "$file" != . ] || continue
    target="$PROTECTION_CORE/$file"
    if [ -d "$source/$file" ] && [ ! -L "$source/$file" ]; then
      mkdir -p -- "$target" || return 1
    elif [ ! -e "$target" ] && [ ! -L "$target" ]; then
      cp -Pp -- "$source/$file" "$target" || return 1
    fi
  done < <(cd -- "$source" && find . | sort | sed 's|^\./||')
  file=$(cat -- "$PROTECTION_STATE/entry")
  if [ "$(core.guarantees.protection::entry_link)" != "$file" ] && [ -e "$PROTECTION_STATE/entry.copy" ]; then
    core.guarantees.protection::set_aside "$PROTECTION_BASE/hey"
    rm -rf -- "$PROTECTION_BASE/hey"
    cp -P -- "$PROTECTION_STATE/entry.copy" "$PROTECTION_BASE/hey" || return 1
  fi
}

# The paths in the core that aren't as in the copy, from the core's root.
core.guarantees.protection::differing() {
  local entry file source="$PROTECTION_STATE/$PROTECTION_COPY"
  while IFS= read -r entry; do
    while IFS= read -r file; do
      if [ -L "$PROTECTION_CORE/$file" ] || [ -L "$source/$file" ]; then
        [ -L "$source/$file" ] && [ "$(readlink "$PROTECTION_CORE/$file" 2>/dev/null)" = "$(readlink "$source/$file")" ] && continue
      elif [ -d "$PROTECTION_CORE/$file" ]; then
        [ ! -d "$source/$file" ] || continue
      elif [ -f "$source/$file" ] && cmp -s -- "$PROTECTION_CORE/$file" "$source/$file"; then
        continue
      fi
      printf '%s\n' "$file"
    done < <(cd -- "$PROTECTION_CORE" && find "./$entry" | sed 's|^\./||')
  done < <(core.guarantees.protection::entries "$PROTECTION_CORE")
}

# Keeps <path> as it is now in this run's folder under changed/, for the
# person to look at.
core.guarantees.protection::set_aside() {
  local place
  [ -e "$1" ] || [ -L "$1" ] || return 0
  place="$PROTECTION_STATE/changed/$(date +%Y%m%d-%H%M%S)-$$"
  mkdir -p -- "$place$(dirname -- "${1#"$PROTECTION_BASE"}")" && cp -RPp -- "$1" "$place${1#"$PROTECTION_BASE"}" 2>/dev/null || true
  printf '%s\n' "$place" > "$PROTECTION_STATE/aside"
}

# --- What came with a commit

core.guarantees.protection::git() {
  git -c core.fsmonitor=false -c core.hooksPath=/dev/null -C "$PROTECTION_BASE" "$@" 2>/dev/null
}

# Every commit the project's refs and HEAD name now.
core.guarantees.protection::refs() {
  command -v git >/dev/null 2>&1 || return 0
  core.guarantees.protection::git show-ref --head --hash || true
}

# Whether the file or folder at <path> is just what HEAD holds, in a commit
# there was before, or one that came from a remote.
core.guarantees.protection::is_committed() {
  local path="${1#"$PROTECTION_BASE"/}" new work status=1
  command -v git >/dev/null 2>&1 && core.guarantees.protection::git rev-parse -q --verify 'HEAD^{commit}' >/dev/null || return 1
  new=$({
    printf 'HEAD\n'
    { cat -- "$PROTECTION_STATE/refs"; core.guarantees.protection::git for-each-ref --format='%(objectname)' refs/remotes; } | sort -u | sed '/^$/d; s/^/^/'
    printf -- '--\n%s\n' "$path"
  } | core.guarantees.protection::git rev-list --ignore-missing --max-count=1 --stdin) || return 1
  [ -z "$new" ] || return 1
  # In the state's own private folder: this file runs without dotHey's helpers
  work="$PROTECTION_STATE/work"
  rm -rf -- "$work" && mkdir -- "$work" || return 1
  if core.guarantees.protection::git archive --format=tar HEAD -- "./$path" > "$work/tar" && tar -xf "$work/tar" -C "$work" 2>/dev/null; then
    if [ -d "$work/$path" ]; then
      ! core.guarantees.protection::same_folder "$1" "$work/$path" || status=0
    else
      ! cmp -s -- "$1" "$work/$path" || status=0
    fi
  fi
  rm -rf -- "$work"
  return "$status"
}

# The core, put back when it changed without right; fails only when it can't
# be made whole. Notes in <state>/restored that it was.
core.guarantees.protection::settle_core() {
  ! core.guarantees.protection::same_core || return 0
  if [ "$(core.guarantees.protection::entry_link)" = "$(cat -- "$PROTECTION_STATE/entry")" ] && core.guarantees.protection::is_committed "$PROTECTION_CORE"; then
    core.guarantees.protection::copy_core
    return
  fi
  core.guarantees.protection::restore_core || return 1
  printf '%s\n' "${PROTECTION_CORE#"$PROTECTION_BASE"/}" >> "$PROTECTION_STATE/restored"
}

# --- The settings files

# Where the copy of the protected <file> is.
core.guarantees.protection::document_path() {
  printf '%s/documents%s\n' "$PROTECTION_STATE" "${1#"$PROTECTION_BASE"}"
}

# <file> as it was, nothing when there was none.
core.guarantees.protection::document() {
  cat -- "$(core.guarantees.protection::document_path "$1")" 2>/dev/null || true
}

core.guarantees.protection::same_document() {
  local copy
  copy=$(core.guarantees.protection::document_path "$1")
  if [ ! -e "$copy" ]; then [ ! -e "$1" ]; return; fi
  cmp -s -- "$1" "$copy"
}

core.guarantees.protection::keep_document() {
  local copy
  copy=$(core.guarantees.protection::document_path "$1")
  if [ ! -f "$1" ]; then rm -f -- "$copy"; return; fi
  mkdir -p -- "$(dirname -- "$copy")" && cp -- "$1" "$copy"
}

core.guarantees.protection::same_documents() {
  local file
  while IFS= read -r file; do
    core.guarantees.protection::same_document "$file" || return 1
  done < "$PROTECTION_STATE/files"
}

# --- Around a call

# Takes everything as it is now as how it should be.
core.guarantees.protection::keep() {
  local file
  core.guarantees.protection::same_core || core.guarantees.protection::copy_core || return 1
  while IFS= read -r file; do
    core.guarantees.protection::same_document "$file" || core.guarantees.protection::keep_document "$file" || return 1
  done < "$PROTECTION_STATE/files"
  core.guarantees.protection::refs > "$PROTECTION_STATE/refs"
}

# Starts watching the call <mark>, one that goes on in the <background>
# (true) or not, with the protected files on stdin: what changed since the last call is the person's, so it's kept; while another
# call still runs, nothing is.
core.guarantees.protection::begin() {
  local mark="$1" background="${2:-false}" files status=0
  files=$(cat)
  (umask 077 && mkdir -p -- "$PROTECTION_STATE/calls") 2>/dev/null && [ -O "$PROTECTION_STATE" ] || return 1
  core.guarantees.protection::lock || return 1
  cmp -s -- "$CORE_DIR/guarantees/protection.sh" "$PROTECTION_STATE/check" \
    || core.guarantees.protection::has_calls \
    || { cp -- "$CORE_DIR/guarantees/protection.sh" "$PROTECTION_STATE/check.new" && mv -f -- "$PROTECTION_STATE/check.new" "$PROTECTION_STATE/check"; } || status=1
  if [ "$status" -eq 0 ] && ! core.guarantees.protection::has_calls; then
    printf '%s\n' "$files" > "$PROTECTION_STATE/files"
    printf '%s\n' "$PROTECTION_BASE" > "$PROTECTION_STATE/project"
    printf '%s\n' "$PROTECTION_DOTHEY" > "$PROTECTION_STATE/dothey"
    core.guarantees.protection::keep || status=1
  fi
  # A background call's mark says so, as it outlives the call
  [ "$status" -ne 0 ] || { ! $background || printf 'background\n'; } > "$PROTECTION_STATE/calls/$mark" || status=1
  core.guarantees.protection::unlock
  return "$status"
}

# Whether a call is being watched and nothing is out of place: what dotHey's
# own command changes from here on is right (renew).
core.guarantees.protection::is_whole() {
  core.guarantees.protection::has_calls && core.guarantees.protection::same_core && core.guarantees.protection::same_documents
}

core.guarantees.protection::renew() {
  core.guarantees.protection::lock || return 1
  core.guarantees.protection::keep || true
  core.guarantees.protection::unlock
}

# The harness's hook after a call, run from the copy: the core is made whole
# first, then dotHey goes on with the event when something was put back or a
# settings file changed. <state> is this file's folder; the rest, bash hey's
# words. The event is on stdin.
core.guarantees.protection::main() {
  local state="$1" input name mark="" status=0
  shift
  [ -f "$state/dothey" ] || exit 0
  input=$(cat)
  core.guarantees.protection::at "$(cat -- "$state/project")" "$(cat -- "$state/dothey")"
  PROTECTION_STATE="$state"
  for name in "$state"/calls/*; do
    name="${name##*/}"
    case "$input" in *"\"tool_use_id\":\"${name#*.}\""* | *"\"tool_use_id\": \"${name#*.}\""*) mark="$name" ;; esac
  done
  [ -n "$mark" ] || exit 0
  core.guarantees.protection::lock || exit 1
  core.guarantees.protection::settle_core || status=$?
  core.guarantees.protection::unlock
  if [ "$status" -ne 0 ]; then
    printf 'dotHey could not put its core back; its copy is in %s.\n' "$state/$PROTECTION_COPY" >&2
    exit 2
  fi
  if [ -s "$state/restored" ] || ! core.guarantees.protection::same_documents; then
    printf '%s' "$input" | bash "$PROTECTION_CORE/system/bin/hey" "$@"
    exit
  fi
  [ -s "$state/calls/$mark" ] || rm -f -- "$state/calls/$mark"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  core.guarantees.protection::main "$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)" "$@"
else
  core.guarantees.protection::at "$BASE" "$DOTHEY_ROOT"
fi
