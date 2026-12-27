# shellcheck shell=bash
# The numbers a stored session gives: bash hey metrics:show.

# @tags f009

SESSION="5f0c2a7e-1b1d-4c55-9a55-0d8f6f1f2a11"

set_up() {
  project::new claude
  settings '"metrics": {"log": true}'
}

# The folder of <session> (the tests') in the log.
session_log() {
  printf '%s/.core/metrics/claude/%s\n' "$DOTHEY" "${1:-$SESSION}"
}

# Adds the mod's line of <event> in <phase> with <members>, <call> seconds in.
engine() {
  mkdir -p "$(session_log)"
  printf '{"time":"2026-12-20T10:00:%02d.000Z","harness":"claude","event":"%s","call":%d,"phase":"%s",%s}\n' \
    "${5:-$3}" "$1" "$3" "$2" "$4" >> "$(session_log)/engine.jsonl"
}

# Adds the hook's line of <event> with the input <members>.
event() {
  mkdir -p "$(session_log "${3-}")"
  printf '{"time":"2026-12-20T10:00:00Z","harness":"claude","event":"%s","input":{"session_id":"%s"%s}}\n' \
    "$1" "${3:-$SESSION}" "${2:+,$2}" >> "$(session_log "${3-}")/events.jsonl"
}

# A whole session: two turns, three calls, one stage, and its end.
whole_session() {
  engine turn.complete started 1 '"input":{"turnId":"a","durationMs":60000}'
  engine turn.complete started 2 '"input":{"turnId":"b","durationMs":30000}'
  engine turn.complete started 3 '"input":{"turnId":"s","durationMs":5000,"agentId":"sub"}'
  engine session.measure started 4 '"input":{"cost":{"usd":0.5}}'
  engine session.measure started 5 '"input":{"cost":{"usd":1.25}}'
  engine turn.step ended 6 '"result":{"usage":{"input_tokens":10,"output_tokens":2,"cache_read_input_tokens":300,"cache_creation_input_tokens":40}}'
  engine turn.step ended 7 '"result":{"usage":{"input_tokens":5,"output_tokens":3,"cache_read_input_tokens":100,"cache_creation_input_tokens":0}}'
  engine hey.metrics.usage ended 0 '"result":{"feature":"f001","stage":"coding","ms":4000,"usd":0.5,"tokens":{"read":300,"written":40,"new":10,"output":2}}' 8
  engine hey.metrics.usage ended 0 '"result":{"feature":"f001","stage":"coding","ms":6000,"usd":0.25,"tokens":{"read":100,"written":0,"new":5,"output":3}}' 9
  engine skill.prompt started 10 '"input":{"skill":"hey-core-tools","text":"twelve chars"}'
  engine tool.call ended 11 '"result":{"deny":"HEY-G-GITDIR: Nothing reads or changes it."}'
  engine prompt.attachment ended 12 '"result":{"text":"a reminder"}'
  engine prompt.attachment ended 13 '"result":{"text":null}'
  engine classic.PreToolUse started 14 '"input":{"tool_name":"Bash"}' 14
  engine classic.PreToolUse ended 14 '"result":{}' 16
  engine prompt.section ended 15 '"result":{"text":"x"}'
  engine prompt.section started 16 '"input":{"name":"communication","text":"x"}'
  engine prompt.section started 17 '"input":{"name":"memory","text":"x"}'
  # Claude Code names no call in a request, only its tool and input
  event PermissionRequest '"tool_name":"Bash","tool_input":{"command":"ls"}'
  event PermissionRequest '"tool_name":"Bash","tool_input":{"command":"rm x"}'
  event PostToolUse '"tool_name":"Bash","tool_input":{"command":"ls"},"tool_use_id":"1","duration_ms":200'
  event PostToolUse '"tool_name":"Read","tool_use_id":"2","duration_ms":10'
  event PostToolUseFailure '"tool_name":"Bash","tool_use_id":"3","duration_ms":50'
  event SessionEnd '"reason":"exit"'
}

shown() {
  json "$1" "$OUTPUT"
}

test_a_session_gives_its_turns_time_cost_and_tokens() {
  whole_session
  hey metrics:show --json
  assert_succeeded
  assert_same "$SESSION" "$(shown .session)"
  # A subagent's turn is part of the one it works for
  assert_same '[2,90000,1.25]' "$(shown '[.turns, .durationMs, .cost.usd]')"
  assert_same '{"new":15,"output":5,"read":400,"written":40}' "$(jq -cS .tokens <<< "$OUTPUT")"
}

test_a_session_gives_its_tools_and_permissions() {
  whole_session
  hey metrics:show --json
  assert_same '["Bash",2,1,250]' "$(shown '.tools[] | select(.name == "Bash") | [.name, .calls, .failed, .durationMs]')"
  assert_same '["Read",1,0,10]' "$(shown '.tools[] | select(.name == "Read") | [.name, .calls, .failed, .durationMs]')"
  assert_same '[2,1]' "$(shown '[.permissions.asked, .permissions.allowed]')"
}

test_a_session_gives_dotheys_part() {
  whole_session
  hey metrics:show --json
  assert_same '[["f001","coding",10000,0.75,460]]' "$(shown '[.features[] | [.feature, .stage, .durationMs, .usd, (.tokens | add)]]')"
  assert_same '[["hey-core-tools",12]]' "$(shown '[.skills[] | [.name, .characters]]')"
  assert_same '[["HEY-G-GITDIR",1]]' "$(shown '[.refusals[] | [.code, .count]]')"
  assert_same '[1,2000]' "$(shown '[.reminders, .addedMs]')"
}

test_sections_about_what_dothey_also_instructs_are_named() {
  whole_session
  hey metrics:show --json
  assert_same '["communication"]' "$(shown .overlaps)"
}

test_the_page_gives_the_same_numbers() {
  whole_session
  hey metrics:show
  assert_succeeded
  assert_contains "1.25 USD" "$OUTPUT"
  assert_contains "HEY-G-GITDIR" "$OUTPUT"
  assert_contains "f001" "$OUTPUT"
}

test_the_numbers_are_the_same_without_jq() {
  local with
  whole_session
  engine skill.prompt started 20 '"input":{"skill":"é","text":"a \"q\"\n\\ é"}'
  hey metrics:show --json
  with="$OUTPUT"
  assert_same '["é",9,1]' "$(shown '.skills[1] | [.name, .characters, .loads]')"
  # shellcheck disable=SC2016
  core 'command() { [ "$2" != jq ] && builtin command "$@"; }
    hey::use core.modules.metrics.report
    core.modules.metrics.report::document "$1"' "$(session_log)"
  assert_same "$with" "$OUTPUT"
}

test_it_is_the_latest_session_unless_one_is_named() {
  event Stop "" older
  touch -t 202601010000 "$(session_log older)/events.jsonl" "$(session_log older)"
  event Stop "" newer
  hey metrics:show --json
  assert_same newer "$(shown .session)"
  hey metrics:show older --json
  assert_same older "$(shown .session)"
}

# --- Nothing to count

test_with_the_log_off_and_nothing_stored_it_needs_the_log_first() {
  settings
  hey metrics:show
  assert_status 5
  settings '"metrics": {"log": true}'
  hey metrics:show
  assert_status 5
}

test_what_is_stored_is_still_read_with_the_log_off() {
  whole_session
  settings
  hey metrics:show --json
  assert_succeeded
  assert_same 2 "$(shown .turns)"
}

test_a_session_that_is_not_stored_is_not_found() {
  whole_session
  hey metrics:show someone-else
  assert_status 4
}

# --- A log that's incomplete

test_without_the_hooks_lines_the_mods_stand_in() {
  engine classic.PostToolUse started 1 '"input":{"tool_name":"Bash","tool_use_id":"1","duration_ms":200}'
  engine session.end started 2 '"input":{}'
  hey metrics:show --json
  assert_same '["Bash",1,200]' "$(shown '.tools[] | [.name, .calls, .durationMs]')"
  assert_same '["events.jsonl"]' "$(shown .missing)"
}

test_without_the_mods_lines_what_only_it_sees_is_named_never_zero() {
  event Stop
  event SessionEnd
  hey metrics:show --json
  assert_same '[1,null,null,null,null]' "$(jq -c '[.turns, .durationMs, .cost, .tokens, .addedMs]' <<< "$OUTPUT")"
  assert_same '["engine.jsonl"]' "$(shown .missing)"
}

test_a_session_still_going_and_a_line_cut_short_are_named() {
  engine turn.complete started 1 '"input":{"turnId":"a","durationMs":60000}'
  event Stop
  printf '{"time":"2026-12-20T10:00:02.000Z","harness":"claude","event":"turn.complete","call":2,"phase":"started","input":{"durationMs":7' >> "$(session_log)/engine.jsonl"
  hey metrics:show --json
  assert_succeeded
  assert_same '[1,60000]' "$(shown '[.turns, .durationMs]')"
  assert_same '["end","lines"]' "$(shown .missing)"
}

# --- A log someone tampered with

test_a_session_name_never_leaves_the_log() {
  local name
  whole_session
  hey metrics:show "$SESSION"
  assert_succeeded
  mkdir "$DOTHEY/.core/metrics/outside"
  cp "$(session_log)/events.jsonl" "$DOTHEY/.core/metrics/outside/"
  for name in ../outside "$DOTHEY/.core/metrics/outside" .. .; do
    hey metrics:show "$name"
    assert_status 2 "$name"
  done
}

test_a_session_folder_that_is_a_link_is_not_followed() {
  mkdir -p "$SCRATCH/elsewhere" "$DOTHEY/.core/metrics/claude"
  printf '{"time":"x","harness":"claude","event":"Stop","input":{}}\n' > "$SCRATCH/elsewhere/events.jsonl"
  ln -s "$SCRATCH/elsewhere" "$(session_log linked)"
  hey metrics:show linked
  assert_status 4
}

test_what_the_log_holds_is_printed_as_text_never_run() {
  # shellcheck disable=SC2016
  event PostToolUse '"tool_name":"\u001b[31m$(touch ran)`touch ran`","tool_use_id":"1","duration_ms":"1+x[$(touch ran)]"'
  event SessionEnd
  hey metrics:show
  assert_succeeded
  assert_not_contains $'\033' "$OUTPUT"
  # shellcheck disable=SC2016
  assert_contains '$(touch ran)' "$OUTPUT"
  assert_absent "$PROJECT/ran"
}
