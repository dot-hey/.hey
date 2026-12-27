# shellcheck shell=bash
# The activity log: every event a harness reports, stored as it came.

# @tags f007

SESSION="5f0c2a7e-1b1d-4c55-9a55-0d8f6f1f2a11"

# The settings with the log on, plus the metrics <members> given.
log_on() {
  settings "\"metrics\": {\"log\": true${1:+, $1}}"
}

# --- What's stored

# Nothing here waits on another program, so dotHey's pauses for one are cut.
storing() {
  project::new claude
  log_on
  bashunit::mock sleep 0
}

# Sends <json> to the log as <event>'s input.
record() {
  printf '%s' "$2" > "$SCRATCH/event.json"
  INPUT="$SCRATCH/event.json" hey metrics:record "$1" --harness claude
}

# An event's input for the tests' session, with more <members>.
input() {
  printf '{"session_id":"%s"%s}' "$SESSION" "${1:+,$1}"
}

# The folder of <session> (the tests') in the log at <path>.
session_log() {
  printf '%s/claude/%s\n' "${1:-$DOTHEY/.core/metrics}" "${2:-$SESSION}"
}

test_an_event_is_stored_whole_as_it_came() {
  local sent line
  storing
  sent=$(input '"prompt":"say \"hi\"\n$(touch ran) é","unknown_field":{"a":[1,2.50,null,false]}')
  record UserPromptSubmit "$sent"
  assert_succeeded
  assert_empty "$OUTPUT"
  line=$(cat "$(session_log)/events.jsonl")
  assert_contains "\"input\":$sent" "$line"
  assert_absent "$PROJECT/ran"
  assert_same '["UserPromptSubmit","claude"]' "$(json '[.event, .harness]' "$line")"
  assert_matches '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$' "$(json .time "$line")"
}

test_events_join_their_session_in_order_one_line_each() {
  storing
  record PreToolUse "$(input)"
  record PostToolUse $'{\n "session_id": "'"$SESSION"$'",\n "a": "b"\n}'
  assert_same $'PreToolUse\nPostToolUse' "$(json_in .event "$(session_log)/events.jsonl")"
  assert_line_count 2 "$(cat "$(session_log)/events.jsonl")"
}

test_events_at_the_same_time_each_have_their_line() {
  project::new claude
  log_on
  input "\"tool_response\":\"$(printf '%020000d' 0)\"" > "$SCRATCH/event.json"
  run bash -c 'for n in 1 2 3 4 5 6; do bash ./hey metrics:record PostToolUse --harness claude < "$1" & done; wait' _ "$SCRATCH/event.json"
  assert_succeeded
  assert_same "PostToolUse PostToolUse PostToolUse PostToolUse PostToolUse PostToolUse" "$(json_in .event "$(session_log)/events.jsonl" | joined)"
  assert_same 6 "$(wc -l < "$(session_log)/events.jsonl" | tr -d ' ')"
}

test_transcripts_are_copied_whole_when_a_turn_ends() {
  storing
  printf '{"type":"assistant","thinking":"hm"}\n' > "$SCRATCH/main.jsonl"
  printf '{"type":"assistant","isSidechain":true}\n' > "$SCRATCH/agent-1.jsonl"
  record Stop "$(input "\"transcript_path\":\"$SCRATCH/main.jsonl\"")"
  record SubagentStop "$(input "\"transcript_path\":\"$SCRATCH/main.jsonl\",\"agent_transcript_path\":\"$SCRATCH/agent-1.jsonl\"")"
  assert_succeeded
  assert_unchanged "$SCRATCH/main.jsonl" "$(session_log)/transcripts/main.jsonl"
  assert_unchanged "$SCRATCH/agent-1.jsonl" "$(session_log)/transcripts/agent-1.jsonl"
}

test_only_transcripts_that_are_there_are_copied() {
  storing
  printf 'TOKEN\n' > "$SCRATCH/secret.env"
  record Stop "$(input "\"transcript_path\":\"$SCRATCH/secret.env\",\"agent_transcript_path\":\"$SCRATCH/gone.jsonl\"")"
  assert_succeeded
  assert_file_exists "$(session_log)/events.jsonl"
  assert_absent "$(session_log)/transcripts"
}

test_the_mods_lines_are_stored_as_they_come() {
  storing
  printf '{"event":"a"}\n{"event":"b"}\n' > "$SCRATCH/lines"
  INPUT="$SCRATCH/lines" hey metrics:append --harness claude --session "$SESSION"
  assert_succeeded
  assert_unchanged "$SCRATCH/lines" "$(session_log)/engine.jsonl"
}

test_an_input_that_is_not_json_is_kept_as_text() {
  storing
  record Stop '{ not "json'
  assert_succeeded
  assert_same '{ not "json' "$(json_in .input "$(session_log "" unknown)/events.jsonl")"
}

test_nothing_is_stored_while_it_is_off() {
  storing
  settings
  record Stop "$(input)"
  assert_succeeded
  assert_absent "$DOTHEY/.core/metrics"
}

# --- Where it's stored

test_the_path_is_absolute_or_from_dotheys_folder() {
  storing
  log_on "\"path\": \"$SCRATCH/elsewhere\""
  record PreToolUse "$(input)"
  assert_file_exists "$(session_log "$SCRATCH/elsewhere")/events.jsonl"
  log_on '"path": "my/logs"'
  record PreToolUse "$(input)"
  assert_file_exists "$(session_log "$DOTHEY/my/logs")/events.jsonl"
  assert_absent "$DOTHEY/.core/metrics"
}

test_a_path_that_cannot_be_written_fails_the_mod_but_never_the_harness() {
  storing
  printf 'a file\n' > "$SCRATCH/taken"
  log_on "\"path\": \"$SCRATCH/taken\""
  record PreToolUse "$(input)"
  assert_succeeded
  assert_empty "$OUTPUT"
  printf '{"event":"a"}\n' > "$SCRATCH/lines"
  INPUT="$SCRATCH/lines" hey metrics:append --harness claude --session "$SESSION"
  assert_status 1
  assert_same "a file" "$(cat "$SCRATCH/taken")"
}

test_it_is_the_persons_alone_and_ignored_by_git() {
  storing
  record PreToolUse "$(input)"
  assert_string_starts_with drwx------ "$(mode_of "$DOTHEY/.core/metrics/claude")"
  assert_string_starts_with -rw------- "$(mode_of "$(session_log)/events.jsonl")"
  git init -q "$PROJECT"
  run git check-ignore -q ".hey/.core/metrics/claude/$SESSION/events.jsonl"
  assert_succeeded
}

test_neither_a_session_id_nor_the_path_leads_it_astray() {
  storing
  record PreToolUse '{"session_id":"../../../escaped"}'
  assert_succeeded
  assert_empty "$(find "$SCRATCH" -name 'escaped*')"
  assert_file_exists "$(session_log "" unknown)/events.jsonl"
  mkdir "$PROJECT/.git"
  log_on "\"path\": \"$PROJECT/.git/logs\""
  record PreToolUse "$(input)"
  assert_succeeded
  assert_absent "$PROJECT/.git/logs"
}
