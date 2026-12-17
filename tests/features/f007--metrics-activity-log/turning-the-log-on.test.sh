# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_the_log_registers_a_background_hook_per_event() {
  log_on
  hey setup --harness claude --yes
  assert_success
  assert_contains "$(recorders UserPromptSubmit)" "metrics:record UserPromptSubmit"
  assert_contains "$(recorders PostToolUse)" "metrics:record PostToolUse"
  assert_contains "$(recorders SessionEnd)" "metrics:record SessionEnd"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.PostToolUse[].hooks[].async')" "true"
}

test_the_log_keeps_the_dispatcher_and_its_failing_closed() {
  log_on
  hey setup --harness claude --yes
  assert_contains "$(registered PreToolUse)" "hooks:run PreToolUse"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.PreToolUse[].hooks[].onFailure')" "block"
}

test_the_session_end_waits_to_be_recorded() {
  log_on
  hey setup --harness claude --yes
  assert_contains "$(recorders SessionEnd)" "metrics:record SessionEnd"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.SessionEnd[].hooks[].async')" ""
}

test_the_mod_is_told_whether_the_log_is_on() {
  hey status:show --json
  assert_equal "$(json_value "$OUTPUT" '.metrics | tostring')" '{"log":false}'
  log_on
  hey status:show --json
  assert_equal "$(json_value "$OUTPUT" .metrics.log)" "true"
}

test_the_log_is_off_by_default() {
  hey setup --harness claude --yes
  assert_success
  assert_not_contains "$(cat "$SANDBOX/$SETTINGS")" "metrics:record"
}

# Edge

test_turning_the_log_off_takes_only_its_hooks_back() {
  mkdir -p "$SANDBOX/.claude"
  printf '{"hooks": {"PostToolUse": [{"hooks": [{"type": "command", "command": "./mine.sh"}]}]}}\n' > "$SANDBOX/$SETTINGS"
  log_on
  hey setup --harness claude --yes
  hey link -y
  assert_contains "$(recorders PostToolUse)" "metrics:record"
  assert_equal "$(recorders PostToolUse | grep -c 'metrics:record')" "1"
  sed 's/"log": true/"log": false/' "$DOTHEY/hey.json" > "$SANDBOX/.settings"
  cp "$SANDBOX/.settings" "$DOTHEY/hey.json"
  hey link -y
  assert_success
  assert_not_contains "$(cat "$SANDBOX/$SETTINGS")" "metrics:record"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.PostToolUse[].hooks[].command')" "./mine.sh"
  assert_contains "$(registered PreToolUse)" "hooks:run PreToolUse"
}

test_dropping_the_harness_takes_the_logs_hooks_back() {
  log_on
  hey setup --harness claude --yes
  assert_contains "$(recorders PostToolUse)" "metrics:record"
  hey setup --harness agents --yes
  assert_success
  assert_not_contains "$(cat "$SANDBOX/$SETTINGS")" "metrics:record"
  assert_equal "$(registered PreToolUse)" ""
}

test_events_a_hook_would_interfere_with_are_left_out() {
  log_on
  hey setup --harness claude --yes
  assert_contains "$(recorders PostToolUse)" "metrics:record"
  assert_equal "$(recorders WorktreeCreate)" ""
  assert_equal "$(recorders MessageDisplay)" ""
}
