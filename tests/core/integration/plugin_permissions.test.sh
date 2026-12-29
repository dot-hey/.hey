# shellcheck shell=bash
# The ask rules of the plugins' commands, as plugins:add, plugins:remove and
# link write them, and the allow rules an earlier release left, as migrate
# takes them out.

# @tags f009 plugins permissions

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

# --- Golden

test_a_plugins_commands_ask_until_it_goes_beside_the_persons_rules() {
  edit_claude '.permissions.ask = ["Bash(git push *)"]'
  stub "$LINK_MOD_SKILLS" "$LINK_RULES"
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  assert_contains "$RULE" "$(asked)"
  remove_plugin acme/widgets
  hey link --remove-uninstalled -y
  assert_succeeded
  assert_same "Bash(git push *)" "$(asked | joined)"
}

test_migrate_drops_the_allow_rules_an_earlier_release_wrote() {
  edit_claude '.permissions.allow = ["Bash(npm test *)", "Bash(bash hey tasks:list *)", "Bash(bash hey events:emit *)", "Bash(bash hey release:push *)"]'
  migration "$MIGRATION"
  assert_succeeded
  assert_same "Bash(npm test *) Bash(bash hey release:push *)" "$(allowed | joined)"
}

# --- Edge

test_migrate_removes_an_allow_list_it_empties() {
  edit_claude '.permissions = {"allow": ["Bash(bash hey tasks:list *)"]}'
  migration "$MIGRATION"
  assert_succeeded
  assert_same null "$(jq -c '.permissions' "$PROJECT/$CLAUDE_SETTINGS")"
}

# --- Adversarial

test_migrate_leaves_settings_that_are_not_json_alone() {
  printf '{ not json' > "$PROJECT/$CLAUDE_SETTINGS"
  migration "$MIGRATION"
  assert_same "{ not json" "$(cat "$PROJECT/$CLAUDE_SETTINGS")"
}
