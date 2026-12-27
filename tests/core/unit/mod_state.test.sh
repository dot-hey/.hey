# shellcheck shell=bash
# Whether a harness's mod is loaded and active: the session its hook started,
# and the session its mod beat for (f013).

# @tags f013

set_up() {
  project::new claude
}

# Runs mod.sh's <function> with the arguments after it.
mod() {
  core 'hey::use core.harnesses.capabilities.mod; name="$1"; shift; "core.harnesses.capabilities.mod::$name" "$@" || exit' "$@"
}

# --- Golden

test_a_mod_that_beat_for_the_session_started_is_active() {
  given mod started claude s1
  given mod beat claude s1
  mod is_active claude
  assert_succeeded
}

test_a_valid_session_id_is_accepted() {
  mod valid_session "0a1b2c3d-4e5f-6789-abcd-ef0123456789"
  assert_succeeded
}

test_the_mode_applied_is_kept() {
  given mod record_applied claude mod
  mod applied claude
  assert_same mod "$OUTPUT"
}

# --- Edge

test_a_mod_that_never_beat_is_not_active() {
  given mod started claude s1
  mod is_active claude
  assert_status 1
}

test_a_beat_for_an_earlier_session_is_not_active() {
  given mod started claude s1
  given mod beat claude s1
  given mod started claude s2
  mod is_active claude
  assert_status 1
}

test_nothing_recorded_is_not_active() {
  mod is_active claude
  assert_status 1
}

test_nothing_applied_yet_answers_nothing() {
  mod applied claude
  assert_empty "$OUTPUT"
}

test_each_harness_has_its_own_state() {
  given mod started claude s1
  given mod beat claude s1
  mod is_active agents
  assert_status 1
}

# --- Adversarial

invalid_sessions() {
  bashunit::data_set ""
  bashunit::data_set "../x"
  bashunit::data_set "a/b"
  bashunit::data_set "a b"
  bashunit::data_set '$(id)'
  bashunit::data_set "$(printf 'a%.0s' $(seq 1 129))"
}

# @data_provider invalid_sessions
test_an_invalid_session_id_is_refused() {
  mod valid_session "$1"
  assert_status 1
}

# @data_provider invalid_sessions
test_a_beat_for_an_invalid_session_is_refused() {
  mod beat claude "$1"
  assert_status 1
}

test_a_session_id_at_the_length_limit_is_accepted() {
  mod valid_session "$(printf 'a%.0s' $(seq 1 128))"
  assert_succeeded
}
