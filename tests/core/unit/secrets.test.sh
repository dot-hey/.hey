# shellcheck shell=bash

# @tags settings

TOKEN_KEY="HEY_RELEASE_TOKEN_SAMPLE"

set_up() {
  project::new
}

test_a_secret_comes_only_from_the_env_file() {
  settings '"gh": {"token": "from-json"}'
  HEY_GH_TOKEN=from-environment core 'hey::secret HEY_GH_TOKEN || printf unset'
  assert_same unset "$OUTPUT"
  printf '# HEY_GH_TOKEN=commented\nHEY_GH_TOKEN=from-env-file\n' > "$PROJECT/.env"
  HEY_GH_TOKEN=from-environment core 'hey::secret HEY_GH_TOKEN'
  assert_same from-env-file "$OUTPUT"
}

test_a_name_dothey_does_not_reserve_is_refused() {
  printf 'GH_TOKEN=hidden\n' > "$PROJECT/.env"
  core 'hey::secret GH_TOKEN'
  assert_status 2
  assert_not_contains hidden "$OUTPUT$ERRORS"
}

test_a_secret_is_not_saved_where_git_would_take_it() {
  git init -q "$PROJECT"
  core 'hey::save_secret "$1" value' "$TOKEN_KEY"
  assert_status 1
  assert_absent "$PROJECT/.env"
}

test_a_secret_is_saved_for_the_person_alone() {
  git init -q "$PROJECT"
  printf '.env\n' > "$PROJECT/.gitignore"
  core 'hey::save_secret "$1" "a value"; hey::secret "$1"' "$TOKEN_KEY"
  assert_same "a value" "$OUTPUT"
  assert_same -rw------- "$(mode_of "$PROJECT/.env")"
}
