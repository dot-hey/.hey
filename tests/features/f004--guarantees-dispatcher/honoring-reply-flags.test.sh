# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

directives() { context | grep -c '^- --' || true; }

# Golden

test_each_flag_adds_its_directive() {
  prompt_submit "fix it --s"
  assert_contains "$(context)" "- --short:"
  prompt_submit "fix it --expand"
  assert_contains "$(context)" "- --expand:"
  prompt_submit "--x review this"
  assert_contains "$(context)" "- --xray:"
  prompt_submit "show x004 --chat"
  assert_contains "$(context)" "- --chat:"
}

# Edge

test_a_prompt_without_flags_adds_nothing() {
  prompt_submit "fix the tests"
  assert_equal "$(context)" ""
}

test_flag_like_words_are_not_flags() {
  prompt_submit "rename --short-name and a--s"
  assert_equal "$(context)" ""
}

test_flags_inside_code_are_not_flags() {
  prompt_submit 'run `ls --s` and\n```\ncmd --x\n```'
  assert_equal "$(context)" ""
}

test_short_wins_over_expand() {
  prompt_submit "explain --s --e"
  assert_contains "$(context)" "- --short:"
  assert_equal "$(directives)" "1"
}

test_a_repeated_flag_counts_once() {
  prompt_submit "--s do it --short"
  assert_equal "$(directives)" "1"
}

# Adversarial

test_a_prompt_that_is_not_json_adds_nothing() {
  hook UserPromptSubmit 'not json --s'
  assert_success
  assert_equal "$(context)" ""
}
