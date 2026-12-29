# shellcheck shell=bash

DESCRIPTION="Update dotHey's core to its latest version."
DOCS="maintenance/updating"
WRITES_CORE=true

hey::use framework.console.args framework.helpers.fs framework.helpers.json framework.console.output framework.console.prompt framework.ui.spinner core.system.update.service

usage() {
  cat <<EOF
Updates dotHey's core ($(hey::relative "$CORE_DIR")/) from
$UPDATE_REPOSITORY_URL ($UPDATE_BRANCH) in one step. Plugins
and your context files are never touched. When the links need refreshing, it
offers to (at a terminal), or says to run bash hey link.

Usage:
  bash hey update [--link [<link options>...]]

Options:
  --link       Refresh the links right after, without asking: runs bash hey
               link with the options that follow, e.g. --link -y --overwrite.
               Options without --link are ignored, with a warning.
  -h, --help   Show this help.

Examples:
  bash hey update
  bash hey update --link -y

Notes:
  - A file is deleted only when the installed version had it and the latest
    doesn't; one you edited is kept and listed.
  - Without a known installed version (state.$UPDATE_COMMIT_STATE in $(hey::relative "$SETTINGS_FILE")), nothing
    is deleted: the files the latest no longer has are listed instead.
  - Plugins update with bash hey plugins:update.
EOF
}

# What the update came to, for the run that started it: update works in the
# background, so it leaves its results as files in UPDATE_WORKSPACE.
UPDATE_RESULT_CHANGED="changed"
UPDATE_RESULT_VERSION="version"
UPDATE_RESULT_FAILURE="failure"
UPDATE_RESULT_EDITED="edited"
UPDATE_RESULT_UNKNOWN="unknown"

# Leaves <line>... as the result <name>; nothing when there are none.
leave() {
  local name="$1"
  shift
  [ $# -eq 0 ] || printf '%s\n' "$@" > "$UPDATE_WORKSPACE/$name"
}

# The whole update from the installed commit <old>, printing nothing: status 1
# with why, and what to do, left as the failure.
update() {
  local old="$1" new source="$UPDATE_SOURCE" tree="$UPDATE_WORKSPACE/tree/$UPDATE_SOURCE" shown
  core.system.update.service::download "$old" \
    || { leave "$UPDATE_RESULT_FAILURE" "The download didn't work, so nothing changed."; return 1; }
  core.system.update.service::latest_of "$UPDATE_NEW_REF" \
    || { leave "$UPDATE_RESULT_FAILURE" "The download doesn't look like dotHey (it has no commit), so nothing changed."; return 1; }
  new="$UPDATE_LATEST_COMMIT"
  shown="${new:0:7}"
  leave "$UPDATE_RESULT_VERSION" "$(core.system.update.service::latest_name)"
  [ "$old" != "$new" ] || return 0
  # Files are only removed against the version they came from
  core.system.update.service::has_commit "$UPDATE_OLD_REF" || old=""
  core.system.update.service::extract "$new" "$source" "$UPDATE_WORKSPACE/tree" && [ -d "$tree/${UPDATE_TREES[0]}" ] \
    || { leave "$UPDATE_RESULT_FAILURE" "The download doesn't look like dotHey ($shown has no $source/${UPDATE_TREES[0]}/), so nothing changed."; return 1; }
  core.system.update.service::compare "$tree"
  if [ -n "$old" ]; then
    core.system.update.service::find_removed "$old" "$new" "$source"
  else
    core.system.update.service::find_unknown "$tree"
  fi
  core.system.update.service::copy "$tree" || {
    leave "$UPDATE_RESULT_FAILURE" "The update didn't finish, so your version stays as it was." "${UPDATE_FAILURES[@]}" "Please fix the errors above, then run: bash hey update"
    return 1
  }
  core.system.update.service::record_version "$new" \
    || { leave "$UPDATE_RESULT_FAILURE" "Files updated, but the new version couldn't be recorded in $(hey::relative "$SETTINGS_FILE") (state.$UPDATE_COMMIT_STATE)."; return 1; }
  leave "$UPDATE_RESULT_EDITED" ${UPDATE_EDITED[@]+"${UPDATE_EDITED[@]}"}
  leave "$UPDATE_RESULT_UNKNOWN" ${UPDATE_UNKNOWN[@]+"${UPDATE_UNKNOWN[@]}"}
  leave "$UPDATE_RESULT_CHANGED" "$new"
}

# Stops with what update left as its failure.
fail_update() {
  local line lines=()
  while IFS= read -r line; do
    lines+=("$line")
  done < <(cat -- "$UPDATE_WORKSPACE/$UPDATE_RESULT_FAILURE" 2>/dev/null)
  [ ${#lines[@]} -gt 0 ] || lines=("The update didn't finish.")
  framework.console.output::fail "${lines[@]}"
}

# The files of the result <name>, if any, under <message>.
list_files() {
  local name="$1" message="$2"
  [ -s "$UPDATE_WORKSPACE/$name" ] || return 0
  framework.console.output::warn "$message"
  sed "s/^/$UI_INDENT/" "$UPDATE_WORKSPACE/$name"
}

# Whether the updated links need refreshing: status 0 when bash hey link
# would change something, 1 when nothing, 2 when it can't tell.
links_need_refresh() {
  local plan actions
  plan=$(hey::call link --preview --json 2>/dev/null) || return 2
  actions=$(framework.helpers.json::values "$plan" '.changes[].action' 2>/dev/null) || return 2
  printf '%s\n' "$actions" | grep -qvx -e skip -e ''
}

# The links after an update: refreshed when asked to (--link), else offered
# when they need it, or the command to run for them.
refresh_links() {
  local status=0
  if $1; then
    shift
    hey::call link "$@"
    return
  fi
  framework.ui.spinner::run "" links_need_refresh || status=$?
  case "$status" in
    1) return 0 ;;
    2) framework.console.output::next "Run bash hey link to check the links." ;;
    *)
      # link shows what changes and asks before applying it.
      if framework.console.prompt::can_ask && framework.console.prompt::confirm "Do you want to refresh the links now?" y; then
        hey::call link || return
      else
        framework.console.output::next "Run bash hey link to refresh the links."
      fi
      ;;
  esac
}

handle() {
  local old name version link=false link_options=() ignored=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --link) link=true; shift; link_options=("$@"); break ;;
      *) ignored+=("$1"); shift ;;
    esac
  done
  # Options are bash hey link's, and only after --link: the update goes on
  # without them.
  if [ ${#ignored[@]} -eq 1 ]; then
    framework.console.output::warn "Ignoring ${ignored[0]}, since it only works after --link."
  elif [ ${#ignored[@]} -gt 1 ]; then
    framework.console.output::warn "Ignoring ${ignored[0]} and $((${#ignored[@]} - 1)) more, since they only work after --link."
  fi
  command -v git >/dev/null || framework.console.output::fail_as "$EXIT_PRECONDITION" "Updating needs git, which isn't installed here."
  old=$(core.system.update.service::installed_commit)
  # The update replaces .core/, so a fallback for its files can't be there.
  FS_TEMP_FALLBACK="$DOTHEY_ROOT/$HEY_TEMP_DIR"
  framework.helpers.fs::make_temp_dir UPDATE_WORKSPACE || framework.console.output::fail "Couldn't create a temporary directory; please check free space and \$TMPDIR."
  UPDATE_REPOSITORY="$UPDATE_WORKSPACE/repository"
  UI_SPINNER_KEEP=false framework.ui.spinner::run "Updating dotHey…" update "$old" || fail_update
  name=$(framework.console.output::bold dotHey)
  version=$(cat -- "$UPDATE_WORKSPACE/$UPDATE_RESULT_VERSION")
  if [ ! -e "$UPDATE_WORKSPACE/$UPDATE_RESULT_CHANGED" ]; then
    framework.console.output::success "$name is up to date ($version)"
    # With --link, the links are refreshed anyway, so one run always ends linked.
    ! $link || hey::call link ${link_options[@]+"${link_options[@]}"}
    return
  fi
  framework.console.output::success "$name updated to $version"
  list_files "$UPDATE_RESULT_EDITED" "Kept the files you edited that dotHey no longer ships; please delete them once reviewed:"
  list_files "$UPDATE_RESULT_UNKNOWN" "These files aren't part of dotHey $version. Please delete any left from older versions and keep your own:"
  # The new core decides what to migrate: its migrate command, in its own
  # process, asks only when a migration is pending here.
  hey::call migrate --if-pending || true
  refresh_links "$link" ${link_options[@]+"${link_options[@]}"}
}
