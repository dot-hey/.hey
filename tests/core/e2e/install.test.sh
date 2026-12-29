# shellcheck shell=bash
# install.sh, from a local archive shaped like GitHub's, into a project with
# nothing of dotHey's.

# @tags f001 setup

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"

# GitHub names the archive's folder <repo>-<branch>: the repo is .hey, so it's
# hidden.
ARCHIVE_TOP=".hey-main"

archive() {
  mkdir -p "$1/$ARCHIVE_TOP"
  cp -R "$SOURCE_DIR" "$1/$ARCHIVE_TOP/$SOURCE_NAME"
  tar -czf "$1/dothey.tar.gz" -C "$1" "$ARCHIVE_TOP"
}

# The same, but its setup only writes down the flags it's given.
archive_recording_setup() {
  local place="$1" DOTHEY="$1/$ARCHIVE_TOP/$SOURCE_NAME"
  archive "$place"
  printf 'DESCRIPTION="Double."\nusage() { :; }\nhandle() { echo "$*" > "$BASE/setup-flags"; }\n' > "$DOTHEY/.core/modules/setup/commands/setup.sh"
  tar -czf "$place/dothey.tar.gz" -C "$place" "$ARCHIVE_TOP"
}

empty_project() {
  project::scratch
  mkdir "$SCRATCH/project"
  project::at "$SCRATCH/project"
}

# Runs the installer as a script with no one to ask, from <archive>.
install_from() {
  local file="$1"
  shift
  run env HEY_INTERNAL_CALL="" HEY_INSTALL_ARCHIVE="$file" HEY_NO_INPUT=1 bash "$REPOSITORY_DIR/install.sh" "$@"
}

install() {
  once archive archive
  install_from "$ONCE/dothey.tar.gz" "$@"
}

test_with_no_one_to_ask_it_links_only_agents_md() {
  empty_project
  install
  assert_succeeded
  assert_same ".hey AGENTS.md hey" "$(cd "$PROJECT" && find . -mindepth 1 -maxdepth 1 | sed 's|^\./||' | joined --sorted)"
  assert_entry_runs .hey "$PROJECT/hey"
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_empty "$(setting '.state.setup.harnesses[]?')"
  assert_empty "$(ls -A "$SCRATCH/tmp")"
  HEY_INTERNAL_CALL="" hey notes:create "first note"
  assert_succeeded
  assert_file_exists "$DOTHEY/Notes/n001--first-note.md"
}

test_it_installs_where_asked_and_hands_setup_the_flags_given() {
  empty_project
  once archive-recording archive_recording_setup
  install_from "$ONCE/dothey.tar.gz" --dir .agents/.hey --harness agents --type parallel --yes
  assert_succeeded
  assert_absent "$PROJECT/.hey"
  assert_entry_runs .agents/.hey "$PROJECT/hey"
  assert_same "--harness agents --type parallel --yes" "$(cat "$PROJECT/setup-flags")"
  hey version
  assert_succeeded
}

test_an_existing_dothey_is_never_installed_over() {
  project::new
  : > "$DOTHEY/marker"
  install
  assert_status 1
  assert_file_exists "$DOTHEY/marker"
}

test_a_broken_download_leaves_nothing_behind() {
  empty_project
  printf 'not an archive' > "$SCRATCH/broken.tar.gz"
  install_from "$SCRATCH/broken.tar.gz"
  assert_status 1
  assert_empty "$(ls -A "$PROJECT")"
}

test_a_place_outside_the_project_is_refused() {
  local place
  empty_project
  for place in ../outside "$SCRATCH/elsewhere" .git/hey; do
    install --dir "$place"
    assert_status 1 "$place"
    assert_empty "$(ls -A "$PROJECT")" "$place"
  done
  assert_absent "$SCRATCH/outside"
  assert_absent "$SCRATCH/elsewhere"
}
