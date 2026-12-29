# shellcheck shell=bash
# This repository is out of the tests' reach. Nothing here could harm it or
# any other: the git behind the tests' own is one that never does what it's
# asked, and only writes down what would have reached it.

# @tags safety

stand_in() {
  project::scratch
  OUTSIDE="$SCRATCH/outside"
  CALLS="$SCRATCH/calls"
  mkdir -p "$OUTSIDE" "$SCRATCH/run/copy"
  : > "$CALLS"
  # Asked for the repository, it names the folder in REPOSITORY
  cat > "$SCRATCH/recorder" <<'RECORDER'
#!/usr/bin/env bash
case " $* " in
  *" rev-parse --absolute-git-dir "*) printf '%s\n' "$REPOSITORY" ;;
  *) printf '%s\n' "$*" >> "$CALLS" ;;
esac
RECORDER
  chmod +x "$SCRATCH/recorder"
}

# The tests' git, run in <folder> with the repository it would find there.
git_in_repository() {
  local repository="$1"
  shift
  (cd "$repository" && CALLS="$CALLS" REPOSITORY="$repository/.git" TESTS_GIT="$SCRATCH/recorder" TESTS_RUN_DIR="$SCRATCH/run" \
    "$SAFE_DIR/git" "$@" 2>&1)
}

test_git_refuses_a_repository_that_is_no_copy() {
  local command
  stand_in
  for command in "remote add other x" "remote set-url origin x" "config user.name someone" "branch extra" "commit -m x" push init status; do
    # As it goes with no project: git -C "" works where the tests run from
    # shellcheck disable=SC2086
    assert_contains refused "$(git_in_repository "$OUTSIDE" -C "" $command)" "$command"
    # shellcheck disable=SC2086
    assert_contains refused "$(git_in_repository "$OUTSIDE" -C "$OUTSIDE" $command)" "$command"
  done
  assert_empty "$(cat "$CALLS")"
}

test_git_works_on_a_copy() {
  stand_in
  assert_empty "$(git_in_repository "$SCRATCH/run/copy" init -q)"
  assert_empty "$(git_in_repository "$SCRATCH/run/copy" remote add origin x)"
  assert_same $'init -q\nremote add origin x' "$(cat "$CALLS")"
}

# Looked at, never tried: were it to fail, a try would connect.
test_nothing_a_test_runs_can_reach_another_machine() {
  local program
  assert_same file "$GIT_ALLOW_PROTOCOL"
  for program in "${OFFLINE_PROGRAMS[@]}"; do
    assert_same "$SAFE_DIR/$program" "$(type -P "$program")"
  done
}

test_nothing_runs_without_a_project_of_its_own() {
  local place
  for place in "" "$REPOSITORY_DIR" "$SOURCE_DIR" /nowhere; do
    assert_contains "no project of its own" "$( (project::check "$place") 2>&1)" "$place"
  done
}

test_the_home_and_the_cache_are_never_the_persons() {
  local folder
  for folder in "$HOME" "$XDG_CACHE_HOME" "$TMPDIR"; do
    assert_contains "$TESTS_RUN_DIR/" "$folder/"
  done
}

test_the_tests_run_from_a_copy_and_know_no_other_project() {
  assert_contains "$TESTS_RUN_DIR/" "$REPOSITORY_DIR/"
  assert_contains "$REPOSITORY_DIR/" "$SOURCE_DIR/"
  assert_empty "$(compgen -e CLAUDE)"
}

# --- What the runner refuses, before it runs anything

refused_runs() {
  bashunit::data_set
  bashunit::data_set --suite unit --suite e2e
  bashunit::data_set --suite nowhere
  bashunit::data_set --run-full-test-suite --suite unit
  bashunit::data_set --suite unit --run-full-test-suite
}

# @data_provider refused_runs
test_the_runner_refuses_what_is_not_one_clear_selection() {
  STATUS=0 ERRORS=""
  OUTPUT=$(bash tests/core/run.sh "$@" 2>&1 < /dev/null) || STATUS=$?
  assert_status 2
}
