# shellcheck shell=bash

# @tags f003 settings

COMMIT="4d342b097ba4acf1850d6caab9d63a52cea45457"

set_up() {
  project::new
}

# Prints each setting <path> as "<path>=<value>", unset ones as <unset>.
settings_of() {
  core 'for path in "$@"; do echo "$path=$(hey::setting "$path" "<unset>")"; done' "$@"
}

env_file() {
  printf '%s\n' "$@" > "$PROJECT/.env"
}

# --- Where a setting comes from

test_a_setting_comes_from_the_defaults_until_the_project_sets_it() {
  settings_of tasks.service
  assert_same tasks.service=file "$OUTPUT"
  settings '"tasks": {"service": "github"}'
  settings_of tasks.service
  assert_same tasks.service=github "$OUTPUT"
}

test_false_is_a_value_and_null_is_none() {
  settings '"general": {"flag": false, "none": null}'
  settings_of general.flag general.none general.missing
  assert_same $'general.flag=false\ngeneral.none=<unset>\ngeneral.missing=<unset>' "$OUTPUT"
}

test_neither_the_environment_nor_the_env_file_sets_a_setting() {
  settings '"tasks": {"service": "github"}'
  env_file HEY_TASKS_SERVICE=from-env-file
  HEY_TASKS_SERVICE=from-environment settings_of tasks.service
  assert_same tasks.service=github "$OUTPUT"
}

test_a_setting_with_no_value_stops_the_run() {
  settings '"tasks": {"service": ""}'
  core 'hey::setting tasks.service'
  assert_status 1
  assert_contains tasks.service "$ERRORS"
}

test_a_path_that_is_not_one_stops_the_run() {
  core 'hey::setting TASKS_SERVICE default'
  assert_status 1
  assert_contains TASKS_SERVICE "$ERRORS"
}

test_a_broken_settings_file_stops_rather_than_falls_back() {
  printf '{"tasks": {"service": "github",}\n' > "$DOTHEY/hey.json"
  core 'hey::setting tasks.service default'
  assert_status 1
  assert_empty "$OUTPUT"
}

test_a_setting_is_saved_in_place() {
  printf '{\n  "state": {"migrations": []},\n  "tasks": {"service": "file"}\n}\n' > "$DOTHEY/hey.json"
  core "hey::save_setting tasks.service '\"github\"'; hey::save_setting general.timezone '\"UTC\"'"
  assert_succeeded
  assert_same '{
  "state": {"migrations": []},
  "tasks": {"service": "github"},
  "general": {"timezone": "UTC"}
}' "$(cat "$DOTHEY/hey.json")"
}

# --- What .env gives through "@env:<KEY>"

test_a_reference_with_no_key_falls_back_to_the_default() {
  settings '"tasks": {"service": "@env:MY_SERVICE"}, "general": {"label": "@env:MY_LABEL"}'
  env_file '# MY_SERVICE=commented'
  settings_of tasks.service general.label
  assert_same $'tasks.service=file\ngeneral.label=<unset>' "$OUTPUT"
}

test_a_reference_is_cast_by_how_it_is_written() {
  settings '"general": {"text": "@env:TEXT", "flag": "@env:FLAG", "count": "@env:COUNT", "quoted": "@env:QUOTED", "none": "@env:NONE", "map": "@env:MAP", "list": "@env:LIST", "loose": "@env:LOOSE"}'
  env_file TEXT=github FLAG=true COUNT=12 'QUOTED="true"' NONE=null 'MAP={"a": 1}' 'LIST=["one", "two"]' 'LOOSE=one, two'
  TEXT=from-environment settings_of general.text general.flag general.count general.quoted general.none general.map general.list general.loose
  assert_same 'general.text=github
general.flag=true
general.count=12
general.quoted=true
general.none=<unset>
general.map={"a":1}
general.list=["one","two"]
general.loose=one, two' "$OUTPUT"
}

test_references_resolve_inside_objects_and_lists() {
  settings '"release": {"remotes": {"github": "@env:REMOTE", "other": "@env:MISSING"}, "exclude": ["@env:FIRST", "hey"]}'
  env_file REMOTE=https://github.com/acme/repo.git FIRST=.hey/
  core 'hey::setting release.remotes'
  assert_same '{"github":"https://github.com/acme/repo.git","other":null}' "$(json . "$OUTPUT")"
  core 'hey::setting release.exclude'
  assert_same '[".hey/","hey"]' "$(json . "$OUTPUT")"
}

test_a_reference_never_gives_a_secret() {
  local key
  env_file HEY_GH_TOKEN=hidden HEY_RELEASE_TOKEN_GITHUB=hidden HEY_ACME_WIDGETS__KEY=hidden
  for key in HEY_GH_TOKEN HEY_RELEASE_TOKEN_GITHUB HEY_ACME_WIDGETS__KEY; do
    settings "\"general\": {\"timezone\": \"@env:$key\", \"list\": [\"@env:$key\"]}"
    core 'hey::setting general.timezone'
    assert_status 1 "$key"
    assert_not_contains hidden "$OUTPUT$ERRORS"
    core 'hey::setting general.list'
    assert_status 1 "$key in a list"
    assert_not_contains hidden "$OUTPUT$ERRORS"
  done
}

test_the_links_and_the_state_take_no_reference() {
  local path
  env_file MY_PATH=elsewhere.md
  settings '"links": {"@hey:RULES.md": ["@env:MY_PATH"]}, "state": {"migrations": ["@env:MY_PATH"]}'
  for path in links state.migrations; do
    core 'hey::use framework.helpers.json framework.helpers.kv; hey::read_setting "$1" ""' "$path"
    assert_status 2 "$path"
    assert_not_contains elsewhere.md "$OUTPUT$ERRORS"
  done
}

test_dotheys_defaults_never_read_the_env_file() {
  env_file MY_ZONE=UTC
  jq '.general.timezone = "@env:MY_ZONE"' "$DOTHEY/.core/hey.defaults.json" > "$SCRATCH/defaults"
  cp "$SCRATCH/defaults" "$DOTHEY/.core/hey.defaults.json"
  core 'hey::setting general.timezone'
  assert_status 1
  assert_empty "$OUTPUT"
}

test_a_reference_is_written_by_hand_only() {
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  core "hey::save_setting general.timezone '\"@env:MY_ZONE\"'"
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

# --- dotHey's own state

test_state_is_saved_and_read_under_state() {
  core "hey::save_state commit '\"$COMMIT\"'; hey::state commit"
  assert_same "$COMMIT" "$OUTPUT"
  assert_same "$COMMIT" "$(setting .state.commit)"
}

test_state_reads_its_default_when_unset() {
  core 'hey::state setup.type none'
  assert_same none "$OUTPUT"
}

test_state_never_reads_the_env_file() {
  env_file "COMMIT=$COMMIT"
  settings '"state": {"commit": "@env:COMMIT", "migrations": ["@env:COMMIT"]}'
  core 'hey::state commit ""'
  assert_status 1
  assert_not_contains "$COMMIT" "$OUTPUT$ERRORS"
  core 'hey::state migrations "[]"'
  assert_status 1
  assert_not_contains "$COMMIT" "$OUTPUT$ERRORS"
}

test_state_is_neither_read_nor_saved_as_a_setting() {
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  core 'hey::setting state.commit ""'
  assert_status 1
  assert_contains hey::state "$ERRORS"
  core "hey::save_setting state.commit '\"$COMMIT\"'"
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_a_plugin_cannot_save_dotheys_state() {
  mkdir -p "$DOTHEY/.plugins/acme/widgets"
  printf 'hey::save_state commit "\\"%s\\""\n' "$COMMIT" > "$DOTHEY/.plugins/acme/widgets/writes.sh"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  core '. "$1"' "$DOTHEY/.plugins/acme/widgets/writes.sh"
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_a_feature_flag_is_on_only_when_true() {
  settings '"featureFlags": {"release": true, "other": "yes"}'
  core 'for flag in release other missing; do hey::feature "$flag" && echo "$flag on" || echo "$flag off"; done'
  assert_same $'release on\nother off\nmissing off' "$OUTPUT"
}

# --- The timezone

test_the_timezone_applies_once_dates_load() {
  project::new genuine
  settings '"general": {"timezone": "Europe/Madrid"}'
  core 'unset TZ; printf "%s|" "${TZ-unset}"; hey::use framework.helpers.date; printf "%s" "${TZ-unset}"'
  assert_same 'unset|Europe/Madrid' "$OUTPUT"
}

test_an_unknown_timezone_leaves_the_systems() {
  project::new genuine
  settings '"general": {"timezone": "Nowhere/Land"}'
  core 'unset TZ; hey::use framework.helpers.date; printf "%s" "${TZ-unset}"'
  assert_same unset "$OUTPUT"
  assert_contains Nowhere/Land "$ERRORS"
}
