# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_context_show_prints_a_section_of_dothey_md() {
  hey context:show reporting
  assert_success
  assert_contains "$OUTPUT" "## Reporting"
  assert_not_contains "$OUTPUT" "## Voice"
  assert_not_contains "$OUTPUT" "<!-- session -->"
}

test_context_show_lists_the_topics() {
  hey context:show
  assert_success
  assert_contains "$OUTPUT" "how-work-flows"
}

test_codes_explain_reads_the_codes_table() {
  hey codes:explain HEY-SETUP --json
  assert_success
  assert_equal "$(json_value "$OUTPUT" .code)" "HEY-SETUP"
  assert_contains "$(json_value "$OUTPUT" .next)" "hey-setup"
}

test_refusals_carry_their_code() {
  shell_call "cat .git/config"
  assert_contains "$(json_value "$HOOK" .hookSpecificOutput.permissionDecisionReason)" "HEY-G-GITDIR"
}

test_the_first_change_names_the_projects_rules() {
  hook PreToolUse "{\"session_id\":\"first-$$\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SANDBOX/a.txt\",\"content\":\"x\"}}"
  assert_contains "$(context)" ".hey/RULES.md"
}

# Edge

test_context_show_refuses_an_unknown_topic() {
  hey context:show nope
  assert_failure
  assert_equal "$STATUS" 4
}

test_codes_explain_refuses_an_unknown_code() {
  hey codes:explain HEY-NOPE
  assert_failure
  assert_equal "$STATUS" 4
}

test_internal_commands_are_not_listed() {
  hey --json
  assert_success
  assert_not_contains "$OUTPUT" '"context:show"'
  assert_not_contains "$OUTPUT" '"codes:explain"'
}

test_the_first_change_reminder_comes_once_per_session() {
  hook PreToolUse "{\"session_id\":\"once-$$\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SANDBOX/a.txt\",\"content\":\"x\"}}"
  hook PreToolUse "{\"session_id\":\"once-$$\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SANDBOX/b.txt\",\"content\":\"x\"}}"
  assert_equal "$(context)" ""
  hook PreToolUse "{\"session_id\":\"other-$$\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SANDBOX/b.txt\",\"content\":\"x\"}}"
  assert_contains "$(context)" ".hey/RULES.md"
}

test_reading_is_not_a_change() {
  hook PreToolUse "{\"session_id\":\"read-$$\",\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$SANDBOX/a.txt\"}}"
  assert_equal "$(context)" ""
}

# Adversarial

test_a_session_id_cannot_reach_outside_the_temp_dir() {
  hook PreToolUse "{\"session_id\":\"../../x\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SANDBOX/a.txt\",\"content\":\"x\"}}"
  assert_success
  assert_equal "$(context)" ""
  assert_no_file "${TMPDIR:-/tmp}/x"
}
