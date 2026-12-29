# shellcheck shell=bash

# @tags f003 f007 update

set_up() {
  project::new
  UPSTREAM="$SCRATCH/upstream"
  DEMO="$UPSTREAM/$SOURCE_NAME/.core/demo"
}

# Runs <code> with the update service pointed at the upstream repository.
update() {
  local code="$1"
  shift
  core "hey::use core.system.update.service; UPDATE_REPOSITORY='$UPSTREAM'; $code" "$@"
}

# An upstream whose commit ships <hey.json>; prints the commit.
upstream_with() {
  mkdir -p "$UPSTREAM/$SOURCE_NAME"
  printf '%s\n' "$1" > "$UPSTREAM/$SOURCE_NAME/hey.json"
  commit_all "$UPSTREAM"
}

test_the_release_and_commit_it_brings_are_recorded() {
  local commit
  commit=$(upstream_with '{"state": {"version": "9.8.7", "commit": ""}}')
  update 'core.system.update.service::record_version "$1"; core.system.update.service::installed_commit' "$commit"
  assert_same "$commit" "$OUTPUT"
  assert_same "9.8.7 $commit" "$(setting '.state | .version + " " + .commit')"
}

test_a_commit_shipping_no_release_records_none() {
  local commit
  commit=$(upstream_with '{"state": {"version": "next"}}')
  update 'core.system.update.service::record_version "$1"' "$commit"
  assert_succeeded
  assert_same " $commit" "$(setting '.state | .version + " " + .commit')"
}

# From one upstream commit to the next, over a project that edited a file.
upgrade_the_demo() {
  local installed="$DOTHEY/.core/demo"
  mkdir -p "$DEMO" "$installed"
  echo old | tee "$DEMO/kept.sh" "$DEMO/gone.sh" "$DEMO/edited.sh" > /dev/null
  OLD=$(commit_all "$UPSTREAM" old)
  cp "$DEMO"/* "$installed/"
  echo mine > "$installed/edited.sh"
  echo new | tee "$DEMO/kept.sh" "$DEMO/added.sh" > /dev/null
  rm "$DEMO/gone.sh" "$DEMO/edited.sh"
  NEW=$(commit_all "$UPSTREAM" new)
  git -C "$UPSTREAM" update-ref refs/dothey/new "$NEW"
  git -C "$UPSTREAM" update-ref refs/dothey/old "$OLD"
  given core 'hey::save_state commit "\"$1\""' "$OLD"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  update 'core.system.update.service::extract "$2" "$3" "$4"
    core.system.update.service::compare "$4/$3"
    core.system.update.service::find_removed "$1" "$2" "$3"
    core.system.update.service::find_unknown "$4/$3"
    core.system.update.service::copy "$4/$3"
    echo "edited: ${UPDATE_EDITED[*]}"
    echo "unknown: ${UPDATE_UNKNOWN[*]}"' "$OLD" "$NEW" "$SOURCE_NAME" "$SCRATCH/tree"
}

test_files_are_replaced_added_and_removed_as_upstream_did() {
  upgrade_the_demo
  assert_succeeded
  assert_same new "$(cat "$DOTHEY/.core/demo/kept.sh")"
  assert_same new "$(cat "$DOTHEY/.core/demo/added.sh")"
  assert_absent "$DOTHEY/.core/demo/gone.sh"
}

test_what_the_project_changed_or_added_is_kept_and_named() {
  upgrade_the_demo
  assert_same mine "$(cat "$DOTHEY/.core/demo/edited.sh")"
  assert_contains "edited: .core/demo/edited.sh" "$OUTPUT"
  assert_contains .core/system/boot.sh "$(sed -n 's/^unknown: //p' <<< "$OUTPUT")"
  assert_file_exists "$DOTHEY/.core/system/boot.sh"
  assert_not_contains hey.json "$OUTPUT"
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_the_activity_log_is_not_listed_as_unknown() {
  mkdir -p "$DOTHEY/.core/metrics/claude/s1" "$SCRATCH/empty"
  : > "$DOTHEY/.core/metrics/claude/s1/events.jsonl"
  : > "$DOTHEY/.core/mine.txt"
  update 'core.system.update.service::find_unknown "$1"; printf "%s\n" "${UPDATE_UNKNOWN[@]}"' "$SCRATCH/empty"
  assert_contains .core/mine.txt "$OUTPUT"
  assert_not_contains .core/metrics "$OUTPUT"
}

# --- The update check (f011)

# @tag f011
test_the_latest_release_and_commit_are_read_from_the_downloaded_ref() {
  local commit version=9.8.7
  commit=$(upstream_with "{\"state\": {\"version\": \"$version\"}}")
  git -C "$UPSTREAM" update-ref refs/dothey/new "$commit"
  update 'core.system.update.service::latest_of refs/dothey/new; echo "$UPDATE_LATEST_COMMIT $UPDATE_LATEST_RELEASE"'
  assert_same "$commit $version" "$OUTPUT"
}

# @tag f011
test_a_latest_that_is_no_release_is_read_as_none() {
  local commit
  commit=$(upstream_with '{"state": {"version": "$(touch pwned) <b>9.9.9</b>"}}')
  git -C "$UPSTREAM" update-ref refs/dothey/new "$commit"
  update 'core.system.update.service::latest_of refs/dothey/new; echo "[$UPDATE_LATEST_RELEASE]"'
  assert_same "[]" "$OUTPUT"
  assert_absent "$PROJECT/pwned"
}

# @tag f011
test_a_ref_that_is_not_there_fails_the_check() {
  upstream_with '{}' > /dev/null
  update 'core.system.update.service::latest_of refs/dothey/new'
  assert_status 1
}

# @tag f011
test_the_check_says_newer_only_when_the_latest_commit_differs() {
  local commit
  commit=$(upstream_with '{"state": {"version": "9.8.7"}}')
  git -C "$UPSTREAM" update-ref refs/dothey/new "$commit"
  given core 'hey::save_state commit "\"$1\""; hey::save_state version "\"1.0.0\""' "$commit"
  update 'core.system.update.service::latest_of refs/dothey/new; core.system.update.service::check_json'
  assert_same '{"installed":{"version":"1.0.0","commit":"'"$commit"'"},"latest":{"version":"9.8.7","commit":"'"$commit"'"},"isNewer":false}' "$OUTPUT"
  given core 'hey::save_state commit "\"$1\""' "$(printf '0%.0s' $(seq 40))"
  update 'core.system.update.service::latest_of refs/dothey/new; core.system.update.service::check_json'
  assert_same true "$(json .isNewer "$OUTPUT")"
}

# --- The whole command (f003)

# An upstream that ships this project's core with one more file, as <version>;
# its commit goes into LATEST.
upstream_ahead() {
  mkdir -p "$UPSTREAM/$SOURCE_NAME"
  double_download "$UPSTREAM"
  cp -R "$DOTHEY/.core" "$UPSTREAM/$SOURCE_NAME/.core"
  : > "$UPSTREAM/$SOURCE_NAME/.core/brought.txt"
  LATEST=$(upstream_with "{\"state\": {\"version\": \"$1\"}}")
  git -C "$UPSTREAM" update-ref refs/dothey/new "$LATEST"
}

test_an_upgrade_brings_the_latest_and_records_it() {
  upstream_ahead 9.8.7
  hey update
  assert_succeeded
  assert_file_exists "$DOTHEY/.core/brought.txt"
  assert_same "9.8.7 $LATEST" "$(setting '.state | .version + " " + .commit')"
}

test_an_upgrade_with_nothing_newer_changes_nothing() {
  upstream_ahead 9.8.7
  git -C "$UPSTREAM" update-ref refs/dothey/old "$LATEST"
  given core 'hey::save_state commit "\"$1\""' "$LATEST"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey update
  assert_succeeded
  assert_absent "$DOTHEY/.core/brought.txt"
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_a_latest_without_a_core_is_refused_and_changes_nothing() {
  mkdir -p "$UPSTREAM"
  double_download "$UPSTREAM"
  LATEST=$(upstream_with '{"state": {"version": "9.8.7"}}')
  git -C "$UPSTREAM" update-ref refs/dothey/new "$LATEST"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey update
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_a_file_that_cannot_be_replaced_leaves_the_version_as_it_was() {
  upstream_ahead 9.8.7
  mkdir "$DOTHEY/.core/brought.txt"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey update
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}
