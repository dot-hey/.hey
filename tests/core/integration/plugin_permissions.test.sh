# shellcheck shell=bash
# The ask rules of the plugins' commands, as plugins:add, plugins:remove and
# link write them, and the allow rules an earlier release left, as migrate
# takes them out.

# @tags f009

CLAUDE_SETTINGS=".claude/settings.json"
RULE="Bash(bash hey acme:hello *)"
MIGRATION="0002-drop-allow-rules"

set_up() {
  continue_from claude claude
}

asked() {
  json_in '.permissions.ask[]?' "$PROJECT/$CLAUDE_SETTINGS"
}

allowed() {
  json_in '.permissions.allow[]?' "$PROJECT/$CLAUDE_SETTINGS"
}

# <filter> on the Claude Code settings.
edit_claude() {
  jq "$1" "$PROJECT/$CLAUDE_SETTINGS" > "$SCRATCH/claude.json" && cp "$SCRATCH/claude.json" "$PROJECT/$CLAUDE_SETTINGS"
}

# The migration as not run yet, as in a project an earlier release set up.
pending() {
  edit_settings ".state.migrations -= [\"$MIGRATION\"]"
}

# --- Golden

test_adding_a_plugin_makes_its_commands_ask() {
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  assert_contains "$RULE" "$(asked)"
}

test_removing_a_plugin_drops_its_ask_rules() {
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  remove_plugin acme/widgets
  hey link --remove-uninstalled -y
  assert_succeeded
  assert_not_contains "$RULE" "$(asked)"
}

test_migrate_drops_the_allow_rules_an_earlier_release_wrote() {
  edit_claude '.permissions.allow = ["Bash(npm test *)", "Bash(bash hey tasks:list *)", "Bash(bash hey events:emit *)", "Bash(bash hey release:push *)"]'
  pending
  hey migrate -y
  assert_succeeded
  assert_same "Bash(npm test *) Bash(bash hey release:push *)" "$(allowed | joined)"
}

# --- Edge

test_link_drops_the_rule_of_a_command_gone_by_hand() {
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  rm -rf "$DOTHEY/.plugins/acme"
  hey link -y
  assert_succeeded
  assert_not_contains "$RULE" "$(asked)"
}

test_the_persons_ask_rules_stay_when_a_plugin_goes() {
  edit_claude '.permissions.ask = ["Bash(git push *)"]'
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  remove_plugin acme/widgets
  hey link --remove-uninstalled -y
  assert_same "Bash(git push *)" "$(asked | joined)"
}

test_migrate_leaves_settings_with_no_allow_rules_of_dotheys_as_they_were() {
  local before
  edit_claude '.permissions = {"deny": ["Bash(rm *)"]}'
  before=$(cat "$PROJECT/$CLAUDE_SETTINGS")
  pending
  hey migrate -y
  assert_succeeded
  assert_same "$before" "$(cat "$PROJECT/$CLAUDE_SETTINGS")"
}

test_migrate_removes_an_allow_list_it_empties() {
  edit_claude '.permissions = {"allow": ["Bash(bash hey tasks:list *)"]}'
  pending
  hey migrate -y
  assert_succeeded
  assert_same null "$(jq -c '.permissions' "$PROJECT/$CLAUDE_SETTINGS")"
}

# --- Adversarial

test_migrate_leaves_settings_that_are_not_json_alone() {
  printf '{ not json' > "$PROJECT/$CLAUDE_SETTINGS"
  pending
  hey migrate -y
  assert_same "{ not json" "$(cat "$PROJECT/$CLAUDE_SETTINGS")"
}
