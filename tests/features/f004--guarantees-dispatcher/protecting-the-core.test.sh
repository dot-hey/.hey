# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_writing_into_the_core_is_refused() {
  tool_call Write "{\"file_path\":\"$DOTHEY/.core/x.sh\",\"content\":\"x\"}"
  assert_denied
  tool_call Edit "{\"file_path\":\"$DOTHEY/.core/DOTHEY.md\",\"old_string\":\"a\",\"new_string\":\"b\"}"
  assert_denied
}

test_removing_dotheys_entries_from_the_settings_is_refused() {
  hey setup --harness claude --yes
  tool_call Edit "{\"file_path\":\"$SANDBOX/$SETTINGS\",\"old_string\":\"hooks:run SessionStart\",\"new_string\":\"true\"}"
  assert_denied
}

# Edge

test_reading_the_core_goes_ahead() {
  shell_call "cat .hey/.core/DOTHEY.md | grep -n dotHey"
  assert_allowed
  tool_call Read "{\"file_path\":\"$DOTHEY/.core/DOTHEY.md\"}"
  assert_allowed
}

test_dotheys_own_commands_go_ahead() {
  shell_call "bash hey upgrade --link -y"
  assert_allowed
}

test_the_core_guard_cannot_be_switched_off() {
  sandbox::settings '"guards": {"coreIntegrity": false}'
  tool_call Write "{\"file_path\":\"$DOTHEY/.core/x.sh\",\"content\":\"x\"}"
  assert_denied
}

test_other_edits_to_the_settings_go_ahead() {
  hey setup --harness claude --yes
  tool_call Edit "{\"file_path\":\"$SANDBOX/$SETTINGS\",\"old_string\":\"{\",\"new_string\":\"{\\\"model\\\": \\\"opus\\\",\"}"
  assert_allowed
}

# Adversarial

test_shell_writes_into_the_core_are_refused() {
  shell_call "sed -i s/a/b/ .hey/.core/DOTHEY.md"
  assert_denied
  shell_call "echo x > .hey/.core/system/boot.sh"
  assert_denied
  shell_call "rm -rf .hey/.core"
  assert_denied
  shell_call "cp evil.sh .hey/.core/system/bin/hey"
  assert_denied
}

test_relative_paths_into_the_core_are_refused() {
  tool_call Write '{"file_path":".hey/.core/x.sh","content":"x"}'
  assert_denied
}
