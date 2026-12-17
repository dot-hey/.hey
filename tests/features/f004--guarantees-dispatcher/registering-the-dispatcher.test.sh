# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_setup_registers_one_dispatcher_entry_per_event() {
  hey setup --harness claude --yes
  assert_success
  assert_contains "$(registered SessionStart)" "hooks:run SessionStart"
  assert_contains "$(registered UserPromptSubmit)" "hooks:run UserPromptSubmit"
  assert_contains "$(registered PreToolUse)" "hooks:run PreToolUse"
  assert_contains "$(registered SubagentStart)" "hooks:run SubagentStart"
}

test_the_tool_guard_fails_closed() {
  hey setup --harness claude --yes
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.PreToolUse[].hooks[].onFailure')" "block"
}

test_the_instructions_point_to_the_fallback() {
  hey setup --harness claude --yes
  assert_contains "$(cat "$DOTHEY/AGENTS.md")" ".core/DOTHEY.md"
  assert_file "$DOTHEY/.core/DOTHEY.md"
}

# Edge

test_the_users_settings_are_kept() {
  mkdir -p "$SANDBOX/.claude"
  printf '{\n  "model": "opus",\n  "hooks": {\n    "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "./mine.sh"}]}]\n  }\n}\n' > "$SANDBOX/$SETTINGS"
  hey setup --harness claude --yes
  assert_success
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.model')" "opus"
  assert_contains "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.PreToolUse[].hooks[].command')" "./mine.sh"
  assert_contains "$(registered PreToolUse)" "hooks:run PreToolUse"
}

test_settings_linked_into_dothey_become_a_file_with_their_content() {
  mkdir -p "$SANDBOX/.claude" "$DOTHEY/shared"
  printf '{"model": "opus"}\n' > "$DOTHEY/shared/settings.json"
  ln -s ../.hey/shared/settings.json "$SANDBOX/$SETTINGS"
  hey setup --harness claude --yes
  assert_success
  [ ! -L "$SANDBOX/$SETTINGS" ] || fail "the settings are still a link"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.model')" "opus"
  assert_contains "$(registered PreToolUse)" "hooks:run PreToolUse"
  assert_equal "$(cat "$DOTHEY/shared/settings.json")" '{"model": "opus"}'
}

test_a_settings_file_that_is_not_json_is_left_untouched() {
  mkdir -p "$SANDBOX/.claude"
  printf '{ not json\n' > "$SANDBOX/$SETTINGS"
  hey setup --harness claude --yes
  assert_success
  assert_equal "$(cat "$SANDBOX/$SETTINGS")" "{ not json"
  assert_link_to "$SANDBOX/.claude/skills/hey-onboarding" "$DOTHEY/.core/modules/onboarding/skills/hey-onboarding"
}

test_linking_again_changes_nothing() {
  hey setup --harness claude --yes
  cp "$SANDBOX/$SETTINGS" "$SANDBOX/.before"
  hey link -y
  assert_success
  assert_equal "$(cat "$SANDBOX/$SETTINGS")" "$(cat "$SANDBOX/.before")"
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.hooks.SessionStart[].hooks[0].command' | grep -c 'hooks:run')" "1"
}

test_dropping_the_harness_takes_dotheys_entries_back() {
  mkdir -p "$SANDBOX/.claude"
  printf '{"model": "opus"}\n' > "$SANDBOX/$SETTINGS"
  hey setup --harness claude --yes
  hey setup --harness agents --yes
  assert_success
  assert_equal "$(registered SessionStart)" ""
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" '.model')" "opus"
}

test_a_preview_writes_nothing() {
  hey setup --harness claude --yes
  rm -f "$SANDBOX/$SETTINGS"
  hey link --dry-run
  assert_no_file "$SANDBOX/$SETTINGS"
}

# Adversarial

test_a_plugin_cannot_write_the_harness_settings() {
  hey setup --harness claude --yes
  cp "$SANDBOX/$SETTINGS" "$SANDBOX/.before"
  hey plugins:new acme/widgets widgets
  manifest "$SANDBOX/widgets" "append:plugin.json->$SETTINGS"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
  hey link -y
  assert_equal "$(cat "$SANDBOX/$SETTINGS")" "$(cat "$SANDBOX/.before")"
}
