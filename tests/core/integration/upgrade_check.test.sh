# shellcheck shell=bash
# bash hey upgrade:check: the one way dotHey asks its remote for the latest
# release, for upgrade and the status panel (f011).

# @tags f011 update

set_up() {
  project::new
}

# Golden

# Edge

test_a_remote_that_cannot_be_reached_fails_and_changes_nothing() {
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  bashunit::mock git 1
  hey upgrade:check --json
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}
