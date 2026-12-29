# shellcheck shell=bash
# Whether a harness's mod is loaded and active: the session its hook started,
# and the session its mod beat for (f013).

# @tags f013 mod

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

test_the_mode_applied_is_kept() {
  given mod record_applied claude mod
  mod applied claude
  assert_same mod "$OUTPUT"
}

# --- Edge

test_a_beat_before_the_session_hook_counts() {
  given mod beat claude s1
  given mod started claude s1
  mod is_active claude
  assert_succeeded
}

test_a_beat_that_cannot_be_kept_is_not_active() {
  printf 'not a folder\n' > "$XDG_CACHE_HOME"
  mod started claude s1
  mod beat claude s1
  mod is_active claude
  assert_status 1
}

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

test_each_harness_has_its_own_state() {
  given mod started claude s1
  given mod beat claude s1
  mod is_active agents
  assert_status 1
}

# --- Adversarial

test_an_invalid_session_id_is_refused() {
  core 'hey::use core.harnesses.capabilities.mod
    for session in "$@"; do
      ! core.harnesses.capabilities.mod::valid_session "$session" || echo "taken: $session"
      ! core.harnesses.capabilities.mod::beat claude "$session" || echo "beat: $session"
    done' "" ../x a/b "a b" '$(id)' "$(printf 'a%.0s' $(seq 1 129))"
  assert_succeeded
  assert_empty "$OUTPUT"
}

test_a_session_id_at_the_length_limit_is_accepted() {
  mod valid_session "$(printf 'a%.0s' $(seq 1 128))"
  assert_succeeded
}
