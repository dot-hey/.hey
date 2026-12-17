# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_an_event_is_stored_whole_as_it_came() {
  log_on
  local sent
  sent=$(input '"prompt":"say \"hi\"\n$(rm -rf .) é","unknown_field":{"a":[1,2.50,null,false]}')
  record UserPromptSubmit "$sent"
  assert_success
  assert_equal "$OUTPUT" ""
  local line
  line=$(cat "$(session_log)/events.jsonl")
  assert_contains "$line" "\"input\":$sent"
  assert_equal "$(json_value "$line" .event)" "UserPromptSubmit"
  assert_equal "$(json_value "$line" .harness)" "claude"
  [[ "$(json_value "$line" .time)" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$ ]] || fail "expected a UTC time"
}

test_events_join_the_session_in_order() {
  log_on
  record PreToolUse "$(input '"tool_name":"Bash"')"
  record PostToolUse "$(input '"tool_name":"Bash"')"
  assert_equal "$(json_value "$(cat "$(session_log)/events.jsonl")" .event)" "PreToolUse"$'\n'"PostToolUse"
}

test_the_transcripts_are_copied_whole_when_a_turn_ends() {
  log_on
  printf '{"type":"assistant","thinking":"hm"}\n' > "$SANDBOX/main.jsonl"
  printf '{"type":"assistant","isSidechain":true}\n' > "$SANDBOX/agent-1.jsonl"
  record Stop "$(input "\"transcript_path\":\"$SANDBOX/main.jsonl\"")"
  record SubagentStop "$(input "\"transcript_path\":\"$SANDBOX/main.jsonl\",\"agent_transcript_path\":\"$SANDBOX/agent-1.jsonl\"")"
  assert_success
  assert_equal "$(cat "$(session_log)/transcripts/main.jsonl")" "$(cat "$SANDBOX/main.jsonl")"
  assert_equal "$(cat "$(session_log)/transcripts/agent-1.jsonl")" "$(cat "$SANDBOX/agent-1.jsonl")"
}

test_the_path_can_be_absolute_or_from_dotheys_folder() {
  log_on "\"path\": \"$SANDBOX/elsewhere\""
  record Stop "$(input)"
  assert_file "$(session_log "$SANDBOX/elsewhere")/events.jsonl"
  log_on '"path": "my/logs"'
  record Stop "$(input)"
  assert_file "$(session_log "$DOTHEY/my/logs")/events.jsonl"
  assert_no_file "$DOTHEY/.core/metrics"
}

test_the_mods_lines_are_stored_as_they_come() {
  log_on
  printf '{"event":"a"}\n{"event":"b"}\n' > "$SANDBOX/.lines"
  run bash -c "bash ./hey metrics:append --harness claude --session $SESSION < .lines"
  assert_success
  assert_equal "$(cat "$(session_log)/engine.jsonl")" "$(cat "$SANDBOX/.lines")"
}

# Edge

test_the_mod_is_told_when_its_lines_are_not_stored() {
  printf 'a file\n' > "$SANDBOX/taken"
  log_on "\"path\": \"$SANDBOX/taken\""
  printf '{"event":"a"}\n' > "$SANDBOX/.lines"
  run bash -c "bash ./hey metrics:append --harness claude --session $SESSION < .lines"
  assert_failure
  assert_equal "$STATUS" 1
}

test_nothing_is_stored_while_the_log_is_off() {
  record Stop "$(input)"
  assert_success
  assert_no_file "$DOTHEY/.core/metrics"
}

test_an_input_that_is_not_json_is_kept_as_text() {
  log_on
  record Stop '{ not "json'
  assert_success
  assert_equal "$(json_value "$(cat "$DOTHEY/.core/metrics/claude/unknown/events.jsonl")" .input)" '{ not "json'
}

test_an_input_on_several_lines_is_one_line() {
  log_on
  record Stop "{"$'\n'" \"session_id\": \"$SESSION\","$'\n'" \"a\": \"b\""$'\n'"}"
  assert_equal "$(wc -l < "$(session_log)/events.jsonl" | tr -d ' ')" "1"
  assert_equal "$(json_value "$(cat "$(session_log)/events.jsonl")" .input.a)" "b"
}

test_events_at_the_same_time_each_have_their_line() {
  log_on
  input "\"tool_response\":\"$(printf '%020000d' 0)\"" > "$SANDBOX/.hook-input"
  run bash -c 'for n in 1 2 3 4 5 6; do bash ./hey metrics:record PostToolUse --harness claude < .hook-input & done; wait'
  assert_equal "$(json_value "$(cat "$(session_log)/events.jsonl")" .event | grep -c PostToolUse)" "6"
  assert_equal "$(wc -l < "$(session_log)/events.jsonl" | tr -d ' ')" "6"
}

test_a_path_that_cannot_be_written_never_fails_the_harness() {
  printf 'a file\n' > "$SANDBOX/taken"
  log_on "\"path\": \"$SANDBOX/taken\""
  record Stop "$(input)"
  assert_success
  assert_equal "$OUTPUT" ""
  assert_equal "$(cat "$SANDBOX/taken")" "a file"
}

test_a_transcript_that_is_gone_still_stores_the_event() {
  log_on
  record Stop "$(input "\"transcript_path\":\"$SANDBOX/gone.jsonl\"")"
  assert_success
  assert_file "$(session_log)/events.jsonl"
  assert_no_file "$(session_log)/transcripts/gone.jsonl"
}

test_an_upgrade_does_not_list_the_log_as_unknown() {
  log_on
  record Stop "$(input)"
  assert_file "$(session_log)/events.jsonl"
  printf 'mine\n' > "$DOTHEY/.core/mine.txt"
  mkdir -p "$SANDBOX/empty"
  core "hey::use core.system.update.service; core.system.update.service::find_unknown '$SANDBOX/empty'; printf '%s\n' \"\${UPDATE_UNKNOWN[@]}\""
  assert_contains "$OUTPUT" ".core/mine.txt"
  assert_not_contains "$OUTPUT" ".core/metrics/"
}

# Adversarial

test_the_log_is_private_and_ignored_by_git() {
  log_on
  record Stop "$(input)"
  assert_equal "$(mode_of "$DOTHEY/.core/metrics/claude")" "drwx------"
  assert_equal "$(mode_of "$(session_log)/events.jsonl")" "-rw-------"
  git -C "$SANDBOX" init -q
  run git check-ignore -q ".hey/.core/metrics/claude/$SESSION/events.jsonl"
  assert_success
}

test_a_session_id_never_leaves_the_path() {
  log_on
  record Stop '{"session_id":"../../../escaped"}'
  assert_success
  assert_no_file "$DOTHEY/escaped"
  assert_file "$DOTHEY/.core/metrics/claude/unknown/events.jsonl"
}

test_nothing_is_stored_inside_git() {
  mkdir -p "$SANDBOX/.git"
  log_on "\"path\": \"$SANDBOX/.git/logs\""
  record Stop "$(input)"
  assert_success
  assert_no_file "$SANDBOX/.git/logs"
}

test_only_transcripts_are_copied() {
  log_on
  printf 'TOKEN\n' > "$SANDBOX/secret.env"
  record Stop "$(input "\"transcript_path\":\"$SANDBOX/secret.env\"")"
  assert_file "$(session_log)/events.jsonl"
  assert_no_file "$(session_log)/transcripts/secret.env"
}
