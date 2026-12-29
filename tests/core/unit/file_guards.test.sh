# shellcheck shell=bash
# The guards on the tools that name their files, each call as Claude Code
# sends it, through dotHey's adapter for it.

# @tags f004 guards

set_up() {
  project::new claude
}

# Sends the <event> of a call about to run to the adapter.
send() {
  core 'hey::use core.harnesses.claude.hooks; core.harnesses.claude.hooks::run PreToolUse "$1"' "$1"
}

# <tool> with the JSON <input> is refused with exactly <code>; "" lets it
# through.
assert_tool_guarded() {
  local code="$1" tool="$2" input="$3"
  send "$(tool_event PreToolUse "$tool" "$input")"
  assert_succeeded "$tool"
  assert_same "${code:+deny $code}" "$(json '.hookSpecificOutput | select(.permissionDecision?) | .permissionDecision + " " + (.permissionDecisionReason | split(":")[0])' "$OUTPUT")" "$tool ${4-$input}"
}

test_every_file_tool_is_kept_out_of_the_git_folder() {
  assert_tool_guarded HEY-G-GITDIR Read "$(object file_path "$PROJECT/.git/HEAD")"
  assert_tool_guarded HEY-G-GITDIR Grep '{"pattern":"x","path":".git"}'
  assert_tool_guarded HEY-G-GITDIR Edit "$(object file_path "$PROJECT/.git/config" old_string a new_string b)"
}

test_the_core_is_written_by_no_tool_by_any_path() {
  local path
  mkdir -p "$PROJECT/deep"
  ln -s ../.hey "$PROJECT/deep/link"
  for path in "$DOTHEY/.core/x.sh" .hey/.core/x.sh "$PROJECT/deep/link/.core/x" "$PROJECT/docs/../.hey/.core/x"; do
    assert_tool_guarded HEY-G-CORE Write "$(object file_path "$path" content x)"
  done
  assert_tool_guarded HEY-G-CORE Edit "$(object file_path "$DOTHEY/.core/DOTHEY.md" old_string a new_string b)"
  assert_tool_guarded "" Read "$(object file_path "$DOTHEY/.core/DOTHEY.md")"
}

test_a_fetch_over_plain_http_is_refused() {
  assert_tool_guarded HEY-G-HTTP WebFetch '{"url":"http://example.com","prompt":"x"}'
  assert_tool_guarded "" WebFetch '{"url":"https://example.com","prompt":"x"}'
}

test_a_call_that_cannot_be_read_is_refused() {
  send 'not json'
  assert_same deny "$(decision)"
  assert_contains HEY-G-UNREADABLE "$OUTPUT"
}

# The input of an edit of .hey/hey.json from <old> to <new>.
settings_edit() {
  jq -nc --arg file "$DOTHEY/hey.json" --arg old "$1" --arg new "$2" --argjson all "${3:-false}" \
    '{file_path: $file, old_string: $old, new_string: $new, replace_all: $all}'
}

test_the_model_cannot_switch_a_guard_off() {
  settings '"note": "true", "guards": {"http": true}'
  assert_tool_guarded HEY-G-GUARDS Edit "$(settings_edit '"http": true' '"http": false')"
  assert_tool_guarded HEY-G-GUARDS Edit "$(settings_edit true false true)"
  assert_tool_guarded HEY-G-GUARDS MultiEdit "$(jq -nc --arg file "$DOTHEY/hey.json" \
    '{file_path: $file, edits: [{old_string: "note", new_string: "memo"}, {old_string: "\"http\": true", new_string: "\"http\": false"}]}')"
  assert_tool_guarded HEY-G-GUARDS Write "$(object file_path "$DOTHEY/hey.json" content '{"guards": {"gitDir": false}}')"
}

test_the_model_edits_every_other_setting() {
  settings '"tasks": {"service": "file"}, "guards": {"http": true}'
  assert_tool_guarded "" Edit "$(settings_edit '"file"' '"github"')"
}

test_the_first_change_of_a_session_names_the_projects_rules() {
  local input
  input=$(object file_path "$PROJECT/a.txt" content x)
  send "$(tool_event PreToolUse Write "$input")"
  assert_contains .hey/RULES.md "$(context)"
  send "$(tool_event PreToolUse Write "$input")"
  assert_succeeded
  assert_empty "$OUTPUT"
  HOOK_SESSION=another
  send "$(tool_event PreToolUse Write "$input")"
  assert_contains .hey/RULES.md "$(context)"
}

test_reading_is_no_change() {
  send "$(tool_event PreToolUse Read "$(object file_path "$PROJECT/a.txt")")"
  assert_succeeded
  assert_empty "$OUTPUT"
}

test_a_session_id_cannot_lead_out_of_the_temporary_folder() {
  HOOK_SESSION=../../x
  send "$(tool_event PreToolUse Write "$(object file_path "$PROJECT/a.txt" content x)")"
  assert_succeeded
  assert_empty "$OUTPUT"
  assert_empty "$(find "$SCRATCH" -name '*first-change*')"
}
