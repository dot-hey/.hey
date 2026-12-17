# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_without_the_style_the_session_carries_the_reply_format() {
  session_start
  assert_equal "$(reply_lines)" "1"
}

test_with_the_style_the_session_leaves_the_reply_format_out() {
  style_in settings.json dotHey
  session_start
  assert_equal "$(reply_lines)" "0"
  assert_contains "$(block)" "## dotHey's rules"
}

# Edge

test_another_style_turns_the_reply_format_off() {
  style_in settings.json dotHey
  style_in settings.local.json Concise
  session_start
  assert_equal "$(reply_lines)" "0"
}

test_the_default_style_turns_it_off_too() {
  style_in settings.local.json default
  session_start
  assert_equal "$(reply_lines)" "0"
}

test_the_local_choice_of_dothey_counts() {
  style_in settings.local.json dotHey
  session_start
  assert_equal "$(reply_lines)" "0"
}

test_unreadable_settings_keep_the_reply_format() {
  mkdir -p "$SANDBOX/.claude"
  printf '{ nope\n' > "$SANDBOX/.claude/settings.json"
  session_start
  assert_equal "$(reply_lines)" "1"
}
