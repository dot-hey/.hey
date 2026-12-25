# shellcheck shell=bash
# dotHey's permission rules in a harness's settings: no allow rule, and an ask
# rule for each of the plugins' commands, beside the person's rules.

# @tags f009

OWN='{
  "permissions": {
    "allow": ["Bash(npm test *)", "Bash(bash hey tasks:list *)"],
    "ask": ["Bash(bash hey tasks:delete *)", "Bash(git push *)"],
    "deny": ["Bash(bash hey upgrade *)"]
  }
}'

set_up() {
  project::new claude
}

# <document> with dotHey's rules for Claude Code <on or off>.
merge() {
  core 'hey::use core.harnesses.capabilities.permissions; core.harnesses.capabilities.permissions::merge claude "$1" "$2" || exit' "$1" "$2"
}

asked() {
  json '.permissions.ask[]?' "$OUTPUT"
}

# The installed plugin <owner>/<name> with the command <command>.
plugin_command() {
  mkdir -p "$DOTHEY/.plugins/$1/commands"
  printf 'DESCRIPTION="Probe."\nhandle() { :; }\n' > "$DOTHEY/.plugins/$1/commands/$2.sh"
}

# --- Golden

test_no_allow_rule_is_written() {
  plugin_command acme/widgets deploy
  merge "" on
  assert_succeeded
  assert_same null "$(jq -c '.permissions.allow' <<< "$OUTPUT")"
}

test_each_plugin_command_gets_an_ask_rule() {
  plugin_command acme/widgets deploy
  plugin_command acme/widgets build
  merge "" on
  assert_same "Bash(bash hey acme:build *) Bash(bash hey acme:deploy *)" "$(asked | joined --sorted)"
}

test_no_core_command_gets_a_rule() {
  merge '{"model": "opus"}' on
  assert_same '{"model":"opus"}' "$(jq -c . <<< "$OUTPUT")"
}

# --- Edge

test_the_persons_rules_stay_and_come_back_as_they_were() {
  plugin_command acme/widgets deploy
  merge "$OWN" on
  assert_same "Bash(bash hey tasks:delete *) Bash(git push *) Bash(bash hey acme:deploy *)" "$(asked | joined)"
  assert_same "$(jq -c '.permissions | {allow, deny}' <<< "$OWN")" "$(jq -c '.permissions | {allow, deny}' <<< "$OUTPUT")"
  merge "$OUTPUT" off
  assert_same "$(jq -S . <<< "$OWN")" "$(jq -S . <<< "$OUTPUT")"
}

test_a_rule_of_a_command_no_longer_installed_goes() {
  merge '{"permissions": {"ask": ["Bash(bash hey acme:deploy *)", "Bash(bash hey tasks:delete *)"]}}' on
  assert_same "Bash(bash hey tasks:delete *)" "$(asked | joined)"
}

test_a_persons_ask_rule_on_a_core_command_is_never_taken_out() {
  merge '{"permissions": {"ask": ["Bash(bash hey tasks:delete *)"]}}' off
  assert_same "Bash(bash hey tasks:delete *)" "$(asked | joined)"
}

test_merging_again_changes_nothing() {
  local once
  plugin_command acme/widgets deploy
  merge "$OWN" on
  once="$OUTPUT"
  merge "$once" on
  assert_same "$once" "$OUTPUT"
}

test_taking_the_rules_out_leaves_nothing_of_dotheys() {
  plugin_command acme/widgets deploy
  merge '{"model": "opus"}' on
  assert_not_empty "$(asked)"
  merge "$OUTPUT" off
  assert_same '{"model":"opus"}' "$(jq -c . <<< "$OUTPUT")"
}

test_permissions_of_another_shape_are_not_touched() {
  local document
  for document in '{ not json' '{"permissions": []}' '{"permissions": {"ask": "Bash"}}'; do
    merge "$document" on
    assert_status 1 "$document"
    assert_empty "$OUTPUT"
  done
}

test_an_allow_of_another_shape_is_none_of_dotheys_business() {
  plugin_command acme/widgets deploy
  merge '{"permissions": {"allow": "Bash"}}' on
  assert_succeeded
  assert_same '"Bash"' "$(jq -c '.permissions.allow' <<< "$OUTPUT")"
}

# --- Adversarial

test_an_unprefixed_command_asks_by_both_its_names() {
  plugin_command acme/widgets deploy
  settings '"plugins": {"unprefixedCommandOwners": ["acme"]}'
  merge "" on
  assert_same "Bash(bash hey acme:deploy *) Bash(bash hey deploy *)" "$(asked | joined --sorted)"
}

test_a_plugin_command_named_like_a_core_one_never_drops_the_persons_rule() {
  mkdir -p "$DOTHEY/.plugins/acme/widgets/commands/tasks"
  printf 'DESCRIPTION="Probe."\nhandle() { :; }\n' > "$DOTHEY/.plugins/acme/widgets/commands/tasks/delete.sh"
  settings '"plugins": {"unprefixedCommandOwners": ["acme"]}'
  merge '{"permissions": {"ask": ["Bash(bash hey tasks:delete *)"]}}' off
  assert_same "Bash(bash hey tasks:delete *)" "$(asked | joined)"
}

test_every_rule_names_one_command_whole() {
  local rule
  plugin_command acme/widgets deploy
  merge "" on
  assert_not_empty "$(asked)"
  while IFS= read -r rule; do
    # :*) would be read as a word of its own, never as the command's end
    assert_matches '^Bash\(bash hey [a-z0-9-]+(:[a-z0-9-]+)* \*\)$' "$rule"
  done <<< "$(asked)"
}
