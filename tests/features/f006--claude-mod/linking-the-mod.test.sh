# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_setup_links_the_mod_as_a_skills_dir_plugin() {
  hey setup --harness claude --yes
  assert_success
  assert_link_to "$SANDBOX/.claude/skills/dothey" "$DOTHEY/$PLUGIN"
}

test_the_plugin_names_its_hooks_module() {
  assert_equal "$(json_value "$(cat "$DOTHEY/$PLUGIN/.claude-plugin/plugin.json")" .name)" "dothey"
  assert_equal "$(json_value "$(cat "$DOTHEY/$PLUGIN/hooks/hooks.json")" '.modules[]')" "./register.js"
  assert_file "$DOTHEY/$PLUGIN/hooks/register.js"
}

# Edge

test_dropping_claude_takes_the_mod_back() {
  hey setup --harness claude --yes
  hey setup --harness agents --yes
  assert_success
  assert_no_file "$SANDBOX/.claude/skills/dothey"
}

test_linking_again_keeps_the_mod() {
  hey setup --harness claude --yes
  hey link -y
  assert_success
  assert_link_to "$SANDBOX/.claude/skills/dothey" "$DOTHEY/$PLUGIN"
}
