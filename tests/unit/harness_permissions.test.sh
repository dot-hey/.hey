# shellcheck shell=bash
# dotHey's allow rules in a harness's settings: its own commands, each named
# whole, beside the person's rules.

# @tags f009

OWN='{
  "permissions": {
    "allow": ["Bash(npm test *)", "Bash(bash hey acme:deploy *)"],
    "ask": ["Bash(bash hey tasks:delete *)"],
    "deny": ["Bash(bash hey upgrade *)"]
  }
}'

set_up() {
  project::new claude
}

# <document> with dotHey's allow rules for Claude Code <on or off>.
merge() {
  core 'hey::use core.harnesses.capabilities.permissions; core.harnesses.capabilities.permissions::merge claude "$1" "$2" || exit' "$1" "$2"
}

allowed() {
  json '.permissions.allow[]' "$OUTPUT"
}

test_every_listed_command_gets_a_rule_of_its_own() {
  local listed
  hey --json
  listed=$(json '.commands[].name | select(startswith("release:") | not) | "Bash(bash hey \(.) *)"' "$OUTPUT")
  merge "" on
  assert_succeeded
  assert_empty "$(comm -23 <(LC_ALL=C sort <<< "$listed") <(allowed | LC_ALL=C sort))"
}

test_the_commands_agents_are_told_to_run_are_allowed_though_not_listed() {
  local command
  merge "" on
  for command in events:emit context:show codes:explain status:show; do
    assert_contains "Bash(bash hey $command *)" "$(allowed)"
  done
}

test_no_rule_covers_more_than_one_of_dotheys_commands() {
  local rule
  merge "" on
  assert_not_empty "$(allowed)"
  while IFS= read -r rule; do
    # :*) would be read as a word of its own, never as the command's end
    assert_matches '^Bash\(bash hey [a-z]+(:[a-z-]+)* \*\)$' "$rule"
  done <<< "$(allowed)"
}

test_what_reaches_beyond_the_project_and_the_hooks_own_commands_still_ask() {
  merge "" on
  assert_not_empty "$(allowed)"
  assert_empty "$(allowed | grep -E 'release|hooks:run|metrics:(record|append)')"
}

test_a_plugins_command_gets_no_rule() {
  mkdir -p "$DOTHEY/.plugins/acme/widgets/commands"
  printf 'DESCRIPTION="Deploy."\nhandle() { :; }\n' > "$DOTHEY/.plugins/acme/widgets/commands/deploy.sh"
  hey --json
  assert_contains acme:deploy "$OUTPUT"
  merge "" on
  assert_not_empty "$(allowed)"
  assert_not_contains acme "$(allowed)"
}

test_the_persons_rules_stay_and_come_back_as_they_were() {
  merge "$OWN" on
  assert_contains "Bash(bash hey tasks:list *)" "$(allowed)"
  assert_same "Bash(npm test *) Bash(bash hey acme:deploy *)" "$(allowed | head -n 2 | joined)"
  assert_same "$(jq -c '.permissions | {ask, deny}' <<< "$OWN")" "$(jq -c '.permissions | {ask, deny}' <<< "$OUTPUT")"
  merge "$OUTPUT" off
  assert_same "$(jq -S . <<< "$OWN")" "$(jq -S . <<< "$OUTPUT")"
}

test_merging_again_changes_nothing() {
  local once
  merge "$OWN" on
  once="$OUTPUT"
  assert_not_empty "$once"
  merge "$once" on
  assert_same "$once" "$OUTPUT"
}

test_taking_the_rules_out_leaves_nothing_of_dotheys() {
  merge '{"model": "opus"}' on
  assert_not_empty "$(allowed)"
  merge "$OUTPUT" off
  assert_same '{"model":"opus"}' "$(jq -c . <<< "$OUTPUT")"
}

test_permissions_of_another_shape_are_not_touched() {
  local document
  for document in '{ not json' '{"permissions": []}' '{"permissions": {"allow": "Bash"}}'; do
    merge "$document" on
    assert_status 1 "$document"
    assert_empty "$OUTPUT"
  done
}
