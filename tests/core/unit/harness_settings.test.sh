# shellcheck shell=bash
# dotHey's part in a harness's settings file: its hooks merged in and taken
# out, and its output style selected once.

# @tags f004 f005 f007 hooks

OWN='{
  "model": "opus",
  "hooks": {
    "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "./mine.sh"}]}]
  }
}'

set_up() {
  project::new claude
}

# <document> with dotHey's hooks for Claude Code <on or off>.
merge() {
  core 'hey::use core.harnesses.capabilities.hooks; core.harnesses.capabilities.hooks::merge claude "$1" "$2" || exit' "$1" "$2"
}

log_on() {
  settings '"metrics": {"log": true}'
}

harness_data() {
  json_in "$1" "$DOTHEY/.core/harnesses/claude/harness.json"
}

# "<event> <command>" for each hook of the document in OUTPUT that runs <what>.
hooks_running() {
  json ".hooks // {} | to_entries[] | .key as \$event | .value[].hooks[] | select(.command | contains(\"$1\")) | \$event + \" \" + .command" "$OUTPUT"
}

test_each_event_dothey_answers_gets_one_hook() {
  merge "" on
  assert_succeeded
  assert_same "$(harness_data '.hooks.events[]' | joined --sorted)" "$(hooks_running hooks:run | cut -d ' ' -f 1 | joined --sorted)"
  # An answer of the log's could stop these two
  assert_empty "$(harness_data '.hooks.record.events[]' | grep -xE 'WorktreeCreate|MessageDisplay')"
  # Only the guards on tool calls fail closed
  assert_same PreToolUse "$(json '.hooks | to_entries[] | select(.value[].hooks[].onFailure == "block") | .key' "$OUTPUT")"
}

test_the_users_settings_stay_and_come_back_as_they_were() {
  with_few_hooks
  merge "$OWN" on
  assert_same opus "$(json .model "$OUTPUT")"
  assert_same "PreToolUse ./mine.sh" "$(hooks_running mine.sh)"
  assert_not_empty "$(hooks_running hooks:run)"
  merge "$OUTPUT" off
  assert_same "$(jq -S . <<< "$OWN")" "$(jq -S . <<< "$OUTPUT")"
}

test_hooks_squeezed_into_lines_are_laid_out_again() {
  with_few_hooks
  local squeezed
  merge "" on
  squeezed=$(jq -r '"{\n  \"hooks\": {\n" + (.hooks | to_entries | map("    \"\(.key)\": \(.value | tojson)") | join(",\n")) + "\n  }\n}"' <<< "$OUTPUT")
  merge "$squeezed" on
  assert_same "$(jq . <<< "$squeezed")" "$OUTPUT"
}

test_settings_that_are_not_json_are_not_touched() {
  merge '{ not json' on
  assert_status 1
  assert_empty "$OUTPUT"
}

# --- The activity log's hooks

test_the_log_gets_a_hook_per_event_that_never_holds_claude_up() {
  with_few_hooks
  log_on
  merge "$OWN" on
  assert_same "$(harness_data '.hooks.record.events[]' | joined --sorted)" "$(hooks_running metrics:record | cut -d ' ' -f 1 | joined --sorted)"
  # Claude stops its background hooks as a session ends, so that one waits
  assert_same SessionEnd "$(json '.hooks | to_entries[] | select(any(.value[].hooks[]; (.command | contains("metrics:record")) and (.async | not))) | .key' "$OUTPUT")"
  assert_same "$(harness_data '.hooks.events | length')" "$(hooks_running hooks:run | wc -l | tr -d ' ')"
}

test_turning_the_log_off_takes_only_its_hooks_back() {
  with_few_hooks
  local without
  merge "$OWN" on
  without=$(jq -S . <<< "$OUTPUT")
  assert_empty "$(hooks_running metrics:record)"
  log_on
  merge "$OWN" on
  assert_not_empty "$(hooks_running metrics:record)"
  settings
  merge "$OUTPUT" on
  assert_same "$without" "$(jq -S . <<< "$OUTPUT")"
}

# --- The output style

# Saves the choice of Claude Code, as setup does once it's linked.
choose_claude() {
  core 'hey::use core.modules.setup.service; core.modules.setup.service::save claude parallel context'
  assert_succeeded
}

selected() {
  json_in .outputStyle "$PROJECT/$SETTINGS"
}

test_the_style_is_selected_as_claude_is_first_chosen_and_never_again() {
  local change
  choose_claude
  assert_same dotHey "$(selected)"
  for change in '.outputStyle = "Concise"' 'del(.outputStyle)'; do
    jq "$change" "$PROJECT/$SETTINGS" > "$SCRATCH/changed" && cp "$SCRATCH/changed" "$PROJECT/$SETTINGS"
    choose_claude
    assert_unchanged "$SCRATCH/changed" "$PROJECT/$SETTINGS"
  done
}

test_a_style_the_project_selects_already_is_kept() {
  mkdir "$PROJECT/.claude"
  printf '{"outputStyle": "Explanatory"}\n' > "$PROJECT/$SETTINGS"
  choose_claude
  assert_same Explanatory "$(selected)"
}
