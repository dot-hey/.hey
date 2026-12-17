# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_events_rules_gives_cores_declarations() {
  hey events:rules --json
  assert_success
  assert_contains "$(json_value "$OUTPUT" '.core.rules[].id')" "banner"
  assert_equal "$(json_value "$OUTPUT" '.plugins[]')" ""
}

test_a_plugins_events_are_declared_after_cores() {
  hey plugins:new acme/widgets widgets
  printf '{"rules": [{"id": "deploy", "on": "tool", "tool": "Bash", "field": "command", "pattern": "^deploy", "event": "deploy"}], "events": {"deploy": {"view": "line"}}}\n' > "$SANDBOX/widgets/dothey/events.json"
  add_plugin acme/widgets widgets
  hey events:rules --json
  assert_success
  assert_equal "$(json_value "$OUTPUT" '.plugins[].plugin')" "acme/widgets"
  assert_equal "$(json_value "$OUTPUT" '.plugins[].events.rules[].id')" "deploy"
}

test_events_emit_prints_the_event_with_its_envelope_and_payload() {
  hey events:emit hey.work.stage.started stage=coding
  assert_success
  assert_equal "$(json_value "$OUTPUT" .name)" "hey.work.stage.started"
  assert_equal "$(json_value "$OUTPUT" .payload.stage)" "coding"
  assert_equal "$(json_value "$OUTPUT" .source.kind)" "emit"
  assert_equal "$(json_value "$OUTPUT" .version)" "1"
  assert_contains "$(json_value "$OUTPUT" .id)" "hey-"
}

test_a_name_declared_with_a_wildcard_can_be_emitted() {
  hey events:emit hey.skills.hey-xray.started skill=hey-xray
  assert_success
  assert_equal "$(json_value "$OUTPUT" .payload.skill)" "hey-xray"
}

test_a_quoted_payload_value_keeps_its_spaces() {
  hey events:emit hey.work.note.added "text=Waiting for review"
  assert_success
  assert_equal "$(json_value "$OUTPUT" .payload.text)" "Waiting for review"
}

test_the_mods_test_copy_matches_cores_declarations() {
  assert_equal "$(cat "$DOTHEY/$PLUGIN/tests/events.fixture.js")" "export default $(cat "$DOTHEY/.core/events.json")"
}

test_the_event_commands_are_not_listed() {
  hey --json
  assert_not_contains "$OUTPUT" '"events:rules"'
  assert_not_contains "$OUTPUT" '"events:emit"'
}

# Edge

test_events_emit_refuses_an_undeclared_event() {
  hey events:emit hey.nothing.happened
  assert_failure
  assert_equal "$STATUS" 4
}

test_events_emit_needs_a_type() {
  hey events:emit
  assert_failure
  assert_equal "$STATUS" 2
}

test_a_plugins_events_that_are_not_json_are_left_out() {
  hey plugins:new acme/widgets widgets
  printf '{ nope\n' > "$SANDBOX/widgets/dothey/events.json"
  add_plugin acme/widgets widgets
  hey events:rules --json
  assert_success
  assert_equal "$(json_value "$OUTPUT" '.plugins[]')" ""
}

# Adversarial

test_events_emit_refuses_a_name_outside_hey() {
  hey events:emit 'hey.work;rm'
  assert_failure
  assert_equal "$STATUS" 2
  hey events:emit evil.thing.done
  assert_failure
  assert_equal "$STATUS" 2
}

test_events_emit_refuses_a_payload_that_is_not_key_value() {
  hey events:emit hey.work.stage.started coding
  assert_failure
  assert_equal "$STATUS" 2
}
