# shellcheck shell=bash
# dotHey's side of Claude Code's hooks: what's registered in its settings, and
# what each event is answered. What the hooks and the answers hold is tested
# in tests/core/unit/.

# @tags f004 f005

# --- What's registered

# The project as Claude Code's, its settings file still to link.
chosen_claude() {
  project::new claude
  edit_settings '.state.setup = {harnesses: ["claude"], type: "parallel", pending: []}'
  mkdir "$PROJECT/.claude"
}

test_the_hooks_are_registered_in_the_settings_claude_reads() {
  outcome_of claude claude
  assert_contains "hooks:run SessionStart" "$(registered SessionStart)"
  assert_contains "hooks:run PreToolUse" "$(registered PreToolUse)"
}

test_settings_linked_into_dothey_become_a_file_of_their_own() {
  chosen_claude
  mkdir "$DOTHEY/shared"
  printf '{"model": "opus"}\n' > "$DOTHEY/shared/settings.json"
  ln -s ../.hey/shared/settings.json "$PROJECT/$SETTINGS"
  hey link -y
  assert_succeeded
  assert_real "$PROJECT/$SETTINGS"
  assert_same opus "$(json_in .model "$PROJECT/$SETTINGS")"
  assert_not_empty "$(registered PreToolUse)"
  assert_same '{"model": "opus"}' "$(cat "$DOTHEY/shared/settings.json")"
}

test_settings_that_cannot_be_read_are_left_as_they_are() {
  chosen_claude
  printf '{ not json\n' > "$PROJECT/$SETTINGS"
  hey link -y
  assert_same '{ not json' "$(cat "$PROJECT/$SETTINGS")"
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
}

# @tag f007
test_the_activity_log_is_registered_only_while_its_on() {
  chosen_claude
  edit_settings '.metrics.log = true'
  given hey link -y
  assert_contains "metrics:record Stop" "$(registered Stop metrics:record)"
  edit_settings '.metrics.log = false'
  given hey link -y
  assert_lacks metrics:record "$PROJECT/$SETTINGS"
  assert_contains "hooks:run Stop" "$(registered Stop)"
}

test_the_hook_after_a_call_runs_before_the_guards_ever_watched_one() {
  local command
  continue_from claude claude
  command=$(json_in '.hooks.PostToolUse[].hooks[].command | select(contains("hooks:run"))' "$PROJECT/$SETTINGS")
  tool_event PostToolUse Skill '{"skill":"hey-core-setup"}' > "$SCRATCH/event.json"
  INPUT="$SCRATCH/event.json" run env CLAUDE_PROJECT_DIR="$PROJECT" bash -c "$command"
  assert_succeeded
  assert_empty "$ERRORS"
}

# @tag f009
test_no_allow_rule_is_written_in_the_settings_claude_reads() {
  outcome_of claude claude
  assert_not_empty "$(registered PreToolUse)"
  assert_same null "$(jq -c '.permissions.allow' "$PROJECT/$SETTINGS")"
}

# @tag f009
test_a_session_is_told_when_the_log_is_on_and_records_nothing() {
  continue_from claude claude
  edit_settings '.metrics.log = true'
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  assert_contains "bash hey link" "$(warning)"
  given hey link -y
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  assert_succeeded
  assert_empty "$(warning)"
  edit_settings '.metrics.log = false'
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  assert_empty "$(warning)"
}

test_the_instructions_say_what_to_read_where_hooks_do_not_run() {
  outcome_of claude claude
  assert_holds .core/DOTHEY.md "$DOTHEY/AGENTS.md"
  assert_file_exists "$DOTHEY/.core/DOTHEY.md"
}

test_linking_again_leaves_the_settings_and_a_preview_writes_none() {
  continue_from claude claude
  cp "$PROJECT/$SETTINGS" "$SCRATCH/before"
  given hey link -y
  assert_unchanged "$SCRATCH/before" "$PROJECT/$SETTINGS"
  rm "$PROJECT/$SETTINGS"
  hey link --preview
  assert_succeeded
  assert_absent "$PROJECT/$SETTINGS"
}

test_dropping_the_harness_takes_dotheys_entries_back() {
  outcome_of claude_dropped claude
  assert_not_contains "bash" "$(cat "$PROJECT/$SETTINGS")"
  assert_same opus "$(json_in .model "$PROJECT/$SETTINGS")"
}

test_a_plugin_cannot_write_the_settings() {
  continue_from claude claude
  cp "$PROJECT/$SETTINGS" "$SCRATCH/before"
  bare_plugin widgets "{\"description\": \"d\", \"append\": {\"plugin.json\": [\"$SETTINGS\"]}}"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
  assert_unchanged "$SCRATCH/before" "$PROJECT/$SETTINGS"
}

# --- dotHey's output style

test_the_style_is_linked_and_selected_when_claude_is_first_chosen() {
  outcome_of claude claude
  assert_links_to "$DOTHEY/.core/REPLIES.md" "$PROJECT/.claude/output-styles/dotHey.md"
  assert_same "$(sed -n 's/^name: //p' "$DOTHEY/.core/REPLIES.md")" "$(json_in .outputStyle "$PROJECT/$SETTINGS")"
}

# --- What's answered, each event sent as Claude Code sends it

test_a_session_and_a_subagent_start_with_dotheys_context() {
  local source
  continue_from claude claude
  for source in startup compact; do
    hook SessionStart "$(object hook_event_name SessionStart source "$source")"
    assert_succeeded
    assert_contains "# dotHey session context" "$(context)" "$source"
  done
  hook SessionStart "$(object hook_event_name SessionStart source startup)" --part 2
  assert_succeeded
  assert_empty "$OUTPUT"
  hook SubagentStart "$(object hook_event_name SubagentStart agent_type Explore)"
  assert_contains "# dotHey session context" "$(context)"
}

# @tag f012
test_every_start_of_a_session_gets_the_same_context() {
  local source first
  continue_from claude claude
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  first=$(context)
  for source in resume clear compact fork; do
    hook SessionStart "$(object hook_event_name SessionStart source "$source")"
    assert_same "$first" "$(context)" "$source"
  done
}

# @tag f012
test_a_subagent_gets_less_than_a_session() {
  local session
  continue_from claude claude
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  session=$(context)
  hook SubagentStart "$(object hook_event_name SubagentStart agent_type Explore)"
  assert_less_than "${#session}" "$(context | wc -c)"
}

test_a_refusal_is_an_answer_never_a_failure() {
  continue_from claude claude
  tool_call Bash "$(object command 'cat .git/config')"
  assert_succeeded
  assert_same deny "$(decision)"
  assert_contains HEY-G-GITDIR "$OUTPUT"
  tool_call Bash "$(object command 'git status')"
  assert_succeeded
  assert_empty "$OUTPUT"
  hook PreToolUse 'not json'
  assert_succeeded
  assert_same deny "$(decision)"
}

test_taking_dotheys_entries_out_of_the_settings_is_refused() {
  continue_from claude claude
  tool_call Edit "$(object file_path "$PROJECT/$SETTINGS" old_string "hooks:run SessionStart" new_string true)"
  assert_same deny "$(decision)"
  assert_contains HEY-G-CORE "$OUTPUT"
  tool_call Edit "$(object file_path "$PROJECT/$SETTINGS" old_string '{' new_string '{"model": "opus",')"
  assert_succeeded
  assert_empty "$(decision)"
}

test_a_prompt_is_told_of_its_flags_and_of_the_last_replys_filler() {
  continue_from claude claude
  hook Stop "$(object hook_event_name Stop session_id "$HOOK_SESSION" last_assistant_message 'Hope this helps.')"
  assert_succeeded
  assert_empty "$OUTPUT"
  prompt_submit 'do it --s'
  assert_contains HEY-R-FILLER "$(context)"
  assert_contains '- --short:' "$(context)"
  prompt_submit 'go on'
  assert_succeeded
  assert_not_contains HEY-R-FILLER "$(context)"
  assert_contains '- --short:' "$(context)"
  hook UserPromptSubmit 'not json --v'
  assert_succeeded
  assert_contains '- --short:' "$(context)"
}

# The settings closest to the user decide; dotHey's style counts as dothey.
test_the_selected_style_is_read_from_the_projects_settings() {
  local shared personal expected
  project::new claude
  mkdir "$PROJECT/.claude"
  while IFS='|' read -r shared personal expected; do
    printf '%s\n' "$shared" > "$PROJECT/.claude/settings.json"
    printf '%s\n' "$personal" > "$PROJECT/.claude/settings.local.json"
    core 'hey::use core.harnesses.claude.hooks; core.guarantees.dispatch::reset; core.harnesses.claude.hooks::style; echo "[$GUARANTEE_REPLIES_STYLE]"'
    assert_same "[$expected]" "$OUTPUT" "$shared $personal"
  done <<'CASES'
{}|{}|
{"outputStyle": "dotHey"}|{}|dothey
{"outputStyle": "dotHey"}|{"outputStyle": "Concise"}|other
{}|{"outputStyle": "dotHey"}|dothey
{}|{"outputStyle": "default"}|other
{ nope|{}|
CASES
}

test_an_answer_past_what_a_hook_gives_comes_in_parts() {
  local whole
  project::new claude
  whole=$(seq 1 4000)
  core 'hey::use core.harnesses.claude.hooks
    for part in 1 2 3 4; do core.harnesses.claude.hooks::part "$1" "$part" > "$2/part$part"; done' "$whole" "$SCRATCH"
  assert_succeeded
  assert_same "$whole" "$(cat "$SCRATCH"/part? | grep -E '^[0-9]+$')"
  assert_empty "$(find "$SCRATCH" -name 'part?' -size +9600c)"
  assert_empty "$(cat "$SCRATCH/part4")"
}
