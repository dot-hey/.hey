# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_setup_registers_the_stop_check() {
  hey setup --harness claude --yes
  assert_contains "$(registered Stop)" "hooks:run Stop"
}

test_filler_at_the_end_is_pointed_out_on_the_next_message() {
  stop_with "Done.\\n\\nLet me know if you need anything else!"
  assert_equal "$HOOK" ""
  next_prompt
  assert_contains "$(context)" "HEY-R-FILLER"
}

test_filler_at_the_start_is_pointed_out() {
  stop_with "Great question! It works like this."
  next_prompt
  assert_contains "$(context)" "HEY-R-FILLER"
}

test_a_generic_offer_is_pointed_out() {
  stop_with "✅ Team invites · Done\\n\\nSay the word and I will start the next one."
  next_prompt
  assert_contains "$(context)" "HEY-R-FILLER"
}

test_it_is_pointed_out_once() {
  stop_with "Hope this helps."
  next_prompt
  next_prompt
  assert_equal "$(context)" ""
}

# Edge

test_a_clean_reply_adds_nothing() {
  stop_with "Done: the tests pass."
  next_prompt
  assert_equal "$(context)" ""
}

test_filler_inside_code_adds_nothing() {
  stop_with 'Added it: `echo hope this helps`\\n```\\nlet me know if\\n```'
  next_prompt
  assert_equal "$(context)" ""
}

test_a_continued_stop_records_nothing() {
  stop_with "Hope this helps." "s-$$" true
  next_prompt
  assert_equal "$(context)" ""
}

test_another_session_is_not_told() {
  stop_with "Hope this helps." "a-$$"
  next_prompt "b-$$"
  assert_equal "$(context)" ""
}

test_the_finding_rides_with_the_flags() {
  stop_with "Hope this helps."
  hook UserPromptSubmit "{\"session_id\":\"s-$$\",\"prompt\":\"do it --s\"}"
  assert_contains "$(context)" "HEY-R-FILLER"
  assert_contains "$(context)" "- --short:"
}

test_another_style_turns_the_check_off() {
  style_in settings.local.json Concise
  stop_with "Hope this helps."
  next_prompt
  assert_equal "$(context)" ""
}

test_the_check_runs_with_dotheys_style() {
  style_in settings.json dotHey
  stop_with "Hope this helps."
  next_prompt
  assert_contains "$(context)" "HEY-R-FILLER"
}

# Adversarial

test_a_session_id_cannot_reach_outside_the_temp_dir() {
  stop_with "Hope this helps." "../../f005-$$"
  assert_no_file "${TMPDIR:-/tmp}/f005-$$"
  next_prompt "../../f005-$$"
  assert_equal "$(context)" ""
}
