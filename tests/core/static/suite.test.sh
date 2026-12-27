# shellcheck shell=bash
# The suite itself: bashunit loads every test file into one shell, so a name
# two of them define, or one a file shares with tests/core/support/, would change
# under another file's tests.

# The functions defined in the files on stdin, one per line.
functions_in() {
  xargs grep -hoE '^[a-z_:]+[a-z0-9_]*\(\)' | LC_ALL=C sort
}

every_test_file() {
  find "$TESTS_DIR" -name '*.test.sh'
}

test_no_test_file_redefines_a_shared_helper() {
  local shared
  shared=$(find "$TESTS_DIR/support" -name '*.sh' | functions_in)
  assert_not_empty "$shared"
  assert_empty "$(every_test_file | functions_in | sort -u | comm -12 - <(LC_ALL=C sort -u <<< "$shared"))"
}

test_scenarios_and_kits_are_defined_once() {
  local named
  named=$(find "$TESTS_DIR" -name '*.sh' | functions_in | grep -E '^(scenario|kit)::')
  assert_not_empty "$named"
  assert_empty "$(uniq -d <<< "$named")"
}

test_no_test_file_is_left_out_of_the_suites() {
  local suites
  suites=$(sed -n 's/^paths = //p' "$REPOSITORY_DIR/.bashunitrc")
  # shellcheck disable=SC2086
  assert_same "$(every_test_file | LC_ALL=C sort)" "$(cd "$REPOSITORY_DIR" && find $suites -name '*.test.sh' | sed "s|^|$REPOSITORY_DIR/|" | LC_ALL=C sort)"
}

# --- This repository is out of the tests' reach. Nothing here could harm it or
# any other: the git behind the tests' own is one that never does what it's
# asked, and only writes down what would have reached it.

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

test_nothing_points_git_at_a_repository() {
  local variable
  for variable in $("$TESTS_GIT" rev-parse --local-env-vars); do
    assert_empty "${!variable-}" "$variable"
  done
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

# --- The whole suite runs only when asked for by name.

# tests/core/run.sh with <arguments>, from the repository, with nobody at a terminal.
run_suite_with() {
  STATUS=0
  ERRORS=""
  OUTPUT=$(cd "$REPOSITORY_DIR" && bash tests/core/run.sh "$@" 2>&1 < /dev/null) || STATUS=$?
}

# How many tests a run of tests/core/run.sh with <arguments> ran, from
# bashunit's JSON report.
tests_run_with() {
  project::scratch
  run_suite_with "$@" --report-json "$SCRATCH/report.json"
  jq -r '.summary.total' "$SCRATCH/report.json"
}

test_a_suite_runs_its_own_tests() {
  assert_same 1 "$(tests_run_with --suite static --filter test_the_runner_refuses_to_run_without_arguments)"
}

test_a_suite_runs_no_test_of_another_suite() {
  assert_same 0 "$(tests_run_with --suite static --filter test_several_values_of_bad_json_are_none)"
}

test_a_run_takes_one_suite() {
  run_suite_with --suite static --suite unit
  assert_status 2
}

test_a_suite_nobody_defined_is_refused() {
  run_suite_with --suite nowhere
  assert_status 2
}

test_the_runner_refuses_to_run_without_arguments() {
  run_suite_with
  assert_status 2
}

test_the_full_suite_option_takes_no_other_option() {
  local option
  for option in "--filter" "--suite"; do
    run_suite_with --run-full-test-suite "$option" static
    assert_status 2
    run_suite_with "$option" static --run-full-test-suite
    assert_status 2
  done
}
