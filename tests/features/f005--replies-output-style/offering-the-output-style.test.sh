# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_setup_links_the_output_style_to_replies_md() {
  hey setup --harness claude --yes
  assert_success
  assert_link_to "$SANDBOX/.claude/output-styles/dotHey.md" "$DOTHEY/.core/REPLIES.md"
}

test_replies_md_is_a_valid_output_style() {
  core "hey::use framework.helpers.frontmatter; framework.helpers.frontmatter::field '$DOTHEY/.core/REPLIES.md' name; framework.helpers.frontmatter::field '$DOTHEY/.core/REPLIES.md' keep-coding-instructions"
  assert_equal "$OUTPUT" "dotHey
true"
}

test_setup_selects_the_style_when_claude_is_first_chosen() {
  hey setup --harness claude --yes
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" .outputStyle)" "dotHey"
}

test_the_reply_format_has_one_source() {
  assert_not_contains "$(cat "$DOTHEY/.core/DOTHEY.md")" "✅ <outcome"
  assert_contains "$(cat "$DOTHEY/.core/REPLIES.md")" "✅ <outcome"
}

test_context_show_reaches_the_reply_sections() {
  hey context:show reporting
  assert_success
  assert_contains "$OUTPUT" "## Reporting"
}

# Edge

test_a_style_the_project_already_selects_is_kept() {
  style_in settings.json Explanatory
  hey setup --harness claude --yes
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" .outputStyle)" "Explanatory"
}

test_a_removed_style_is_never_selected_again() {
  hey setup --harness claude --yes
  core "hey::use framework.helpers.json framework.helpers.fs; framework.helpers.json::delete \"\$(cat '$SANDBOX/$SETTINGS')\" .outputStyle | framework.helpers.fs::write '$SANDBOX/$SETTINGS'"
  hey setup --harness claude --yes
  hey link -y
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" .outputStyle)" ""
}

test_adding_another_harness_leaves_the_style_alone() {
  hey setup --harness claude --yes
  style_in settings.json Concise
  hey setup --harness claude,agents --yes
  assert_equal "$(json_value "$(cat "$SANDBOX/$SETTINGS")" .outputStyle)" "Concise"
}

test_unlinking_claude_takes_the_style_back() {
  hey setup --harness claude --yes
  hey setup --harness agents --yes
  assert_success
  assert_no_file "$SANDBOX/.claude/output-styles/dotHey.md"
}
