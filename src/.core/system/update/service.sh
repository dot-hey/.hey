# shellcheck shell=bash

hey::use framework.helpers.fs framework.helpers.text

UPDATE_REPOSITORY_URL="https://github.com/dot-hey/.hey.git"
UPDATE_BRANCH="main"
UPDATE_SOURCE="src"
UPDATE_TREES=("$(basename -- "$CORE_DIR")")
# The activity log's default folder: the project's data, not a file dotHey
# ships, so an upgrade leaves it out.
UPDATE_ACTIVITY_LOG="$(basename -- "$CORE_DIR")/metrics"
UPDATE_COMMIT_STATE="commit"
UPDATE_RELEASE_STATE="version"
UPDATE_COMMIT_PATTERN='^[0-9a-f]{40}([0-9a-f]{24})?$'
UPDATE_NEW_REF="refs/dothey/new"
UPDATE_OLD_REF="refs/dothey/old"
UPDATE_DEFAULT_NAME=".hey"

UPDATE_ADDED=()
UPDATE_UPDATED=()
UPDATE_REMOVED=()
UPDATE_EDITED=()
UPDATE_UNKNOWN=()
UPDATE_UNCHANGED=0
UPDATE_FAILURES=()
UPDATE_LATEST_COMMIT=""
UPDATE_LATEST_RELEASE=""

core.system.update.service::git() {
  git -c core.fsmonitor=false -c core.hooksPath=/dev/null -c protocol.allow=never -c protocol.https.allow=always \
    -C "$UPDATE_REPOSITORY" "$@"
}

core.system.update.service::installed_commit() {
  local commit
  commit=$(hey::state "$UPDATE_COMMIT_STATE" "") && [ -n "$commit" ] || return 0
  [[ "$commit" =~ $UPDATE_COMMIT_PATTERN ]] || hey::abort "state.$UPDATE_COMMIT_STATE in $(hey::relative "$SETTINGS_FILE") isn't a commit hash." "Please set it to the installed commit, or remove it."
  printf '%s\n' "$commit"
}

core.system.update.service::download() {
  local old="$1" repository="$UPDATE_REPOSITORY_URL" branch="$UPDATE_BRANCH"
  git init -q -- "$UPDATE_REPOSITORY" || return 1
  GIT_TERMINAL_PROMPT=0 core.system.update.service::git fetch -q --depth 1 --no-tags "$repository" "+refs/heads/$branch:$UPDATE_NEW_REF" || return 1
  [ -z "$old" ] || GIT_TERMINAL_PROMPT=0 core.system.update.service::git fetch -q --depth 1 --no-tags "$repository" "+$old:$UPDATE_OLD_REF" || true
}

# The latest dotHey on the remote: downloads its branch (and the installed
# <old> commit, when given), then reads it as latest_of does. Fails 1 when the
# download fails, 2 when it holds no commit.
core.system.update.service::latest() {
  core.system.update.service::download "${1-}" || return 1
  core.system.update.service::latest_of "$UPDATE_NEW_REF" || return 2
}

# The commit at <ref> and the release it ships, into UPDATE_LATEST_COMMIT and
# UPDATE_LATEST_RELEASE (empty when it ships none, or anything but N.N.N).
# Fails when <ref> holds no commit.
core.system.update.service::latest_of() {
  core.system.update.service::has_commit "$1" || return 1
  UPDATE_LATEST_COMMIT=$(core.system.update.service::git rev-parse --verify "$1^{commit}")
  UPDATE_LATEST_RELEASE=$(core.system.update.service::release_of "$UPDATE_LATEST_COMMIT" "$UPDATE_SOURCE")
}

# What latest_of read, as people know it: its release (v1.2.3), or its short
# commit when it ships none.
core.system.update.service::latest_name() {
  printf '%s\n' "${UPDATE_LATEST_RELEASE:+v}${UPDATE_LATEST_RELEASE:-${UPDATE_LATEST_COMMIT:0:7}}"
}

# What is installed and what latest_of read, as JSON: {"installed",
# "latest"} ({"version", "commit"}, each null when unknown) and "isNewer",
# true when the latest commit is another than the installed one.
core.system.update.service::check_json() {
  local installed newer=false
  hey::use framework.helpers.json
  installed=$(core.system.update.service::installed_commit)
  [ -z "$UPDATE_LATEST_COMMIT" ] || [ "$UPDATE_LATEST_COMMIT" = "$installed" ] || newer=true
  printf '{"installed":{"version":%s,"commit":%s},"latest":{"version":%s,"commit":%s},"isNewer":%s}\n' \
    "$(core.system.update.service::json_or_null "$(hey::version)")" "$(core.system.update.service::json_or_null "$installed")" \
    "$(core.system.update.service::json_or_null "$UPDATE_LATEST_RELEASE")" "$(core.system.update.service::json_or_null "$UPDATE_LATEST_COMMIT")" "$newer"
}

# <text> as a JSON string, or null when it's empty.
core.system.update.service::json_or_null() {
  if [ -n "$1" ]; then framework.helpers.json::string "$1"; else printf 'null'; fi
}

core.system.update.service::has_commit() {
  core.system.update.service::git rev-parse -q --verify "$1^{commit}" >/dev/null
}

core.system.update.service::summary() {
  core.system.update.service::git log -1 --format='%h %s' "$1"
}

core.system.update.service::pathspecs() {
  local source="$1" tree
  for tree in "${UPDATE_TREES[@]}"; do
    printf ':(literal)%s/%s\n' "$source" "$tree"
  done
}

core.system.update.service::renamed() {
  if [ "$DOTHEY_NAME" = "$UPDATE_DEFAULT_NAME" ]; then
    cat
  else
    sed "s|\\$UPDATE_DEFAULT_NAME/|$(framework.helpers.text::escape_replacement "$DOTHEY_NAME/")|g"
  fi
}

core.system.update.service::extract() {
  local commit="$1" source="$2" destination="$3" file pathspecs=()
  while IFS= read -r file; do
    pathspecs+=("$file")
  done < <(core.system.update.service::pathspecs "$source")
  mkdir -p -- "$destination"
  core.system.update.service::git archive --format=tar "$commit" -- "${pathspecs[@]}" | tar -x -C "$destination" || return 1
  [ "$DOTHEY_NAME" != "$UPDATE_DEFAULT_NAME" ] || return 0
  grep -rl --null --binary-files=without-match -F "$UPDATE_DEFAULT_NAME/" "$destination" \
    | while IFS= read -r -d '' file; do
        core.system.update.service::renamed < "$file" > "$file.renamed" && cat "$file.renamed" > "$file" && rm -f -- "$file.renamed"
      done
}

core.system.update.service::tree_files() {
  local root="$1" tree
  for tree in "${UPDATE_TREES[@]}"; do
    [ -d "$root/$tree" ] || continue
    (cd -- "$root" && find "$tree" \( -type f -o -type l \) -print0)
  done | sort -z
}

core.system.update.service::compare() {
  local tree="$1" relative
  while IFS= read -r -d '' relative; do
    if [ ! -e "$DOTHEY_ROOT/$relative" ] && [ ! -L "$DOTHEY_ROOT/$relative" ]; then
      UPDATE_ADDED+=("$relative")
    elif [ -L "$tree/$relative" ] || [ -L "$DOTHEY_ROOT/$relative" ] || ! cmp -s -- "$tree/$relative" "$DOTHEY_ROOT/$relative"; then
      UPDATE_UPDATED+=("$relative")
    else
      UPDATE_UNCHANGED=$((UPDATE_UNCHANGED + 1))
    fi
  done < <(core.system.update.service::tree_files "$tree")
}

core.system.update.service::find_removed() {
  local old="$1" new="$2" source="$3" path relative destination pathspecs=() spec
  while IFS= read -r spec; do
    pathspecs+=("$spec")
  done < <(core.system.update.service::pathspecs "$source")
  while IFS= read -r -d '' path; do
    relative="${path#"$source"/}"
    [ "$relative" != "$path" ] || continue
    destination=$(framework.helpers.fs::within "$relative" "$DOTHEY_ROOT") || continue
    [ -e "$destination" ] || [ -L "$destination" ] || continue
    if [ ! -L "$destination" ] && core.system.update.service::git show "$old:$path" | core.system.update.service::renamed | cmp -s - "$destination"; then
      UPDATE_REMOVED+=("$relative")
    else
      UPDATE_EDITED+=("$relative")
    fi
  done < <(core.system.update.service::git diff -z --no-renames --diff-filter=D --name-only "$old" "$new" -- "${pathspecs[@]}")
}

core.system.update.service::find_unknown() {
  local tree="$1" relative
  while IFS= read -r -d '' relative; do
    [[ "$relative" != "$UPDATE_ACTIVITY_LOG"/* ]] || continue
    [ -e "$tree/$relative" ] || [ -L "$tree/$relative" ] || UPDATE_UNKNOWN+=("$relative")
  done < <(core.system.update.service::tree_files "$DOTHEY_ROOT")
}

core.system.update.service::copy() {
  local tree="$1" relative destination partial
  for relative in ${UPDATE_ADDED[@]+"${UPDATE_ADDED[@]}"} ${UPDATE_UPDATED[@]+"${UPDATE_UPDATED[@]}"}; do
    destination="$DOTHEY_ROOT/$relative"
    partial="$destination.hey-update-$$"
    if [ ! -d "$destination" ] || [ -L "$destination" ]; then
      if mkdir -p -- "$(dirname -- "$destination")" && cp -P -p -- "$tree/$relative" "$partial" && mv -f -- "$partial" "$destination"; then
        continue
      fi
    fi
    rm -f -- "$partial"
    UPDATE_FAILURES+=("Couldn't copy $relative.")
  done
  for relative in ${UPDATE_REMOVED[@]+"${UPDATE_REMOVED[@]}"}; do
    if rm -f -- "$DOTHEY_ROOT/$relative"; then
      framework.helpers.fs::prune_empty_parents "$DOTHEY_ROOT/$relative" "$DOTHEY_ROOT"
    else
      UPDATE_FAILURES+=("Couldn't remove $relative.")
    fi
  done
  [ ${#UPDATE_FAILURES[@]} -eq 0 ]
}

# The release <commit> ships, from its hey.json in <source>: N.N.N, or
# nothing.
core.system.update.service::release_of() {
  local release
  hey::use framework.helpers.json
  release=$(framework.helpers.json::values "$(core.system.update.service::git show "$1:$2/hey.json" 2>/dev/null)" .state.version 2>/dev/null) || return 0
  [[ "$release" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] && printf '%s\n' "$release"
  return 0
}

# Records what is installed now: <commit>, and the release it ships from
# <source>.
core.system.update.service::record_version() {
  local release
  release=$(core.system.update.service::release_of "$1" "${2:-$UPDATE_SOURCE}")
  hey::use framework.helpers.json
  hey::save_state "$UPDATE_COMMIT_STATE" "\"$1\"" \
    && hey::save_state "$UPDATE_RELEASE_STATE" "$(framework.helpers.json::string "$release")"
}
