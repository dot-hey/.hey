# shellcheck shell=bash
# What a program changes on its own is found after the call and put back.
#
# No program runs here: the watch only sees the files before and after a call,
# so the test makes the change itself, on its project's whole paths, and moves
# what should go missing aside. Were the watch to fail, nothing is lost.

# @tags f004

set_up() {
  continue_from claude claude
  # The harness read its settings before any call
  AFTER_CALL=$(registered PostToolUse)
}

# --- Calls, with the harness's own steps around them

call_starts() {
  hook PreToolUse "$(call_event PreToolUse "$@")"
}

call_ends() {
  call_event PostToolUse "$@" > "$SCRATCH/event.json"
  INPUT="$SCRATCH/event.json" run env CLAUDE_PROJECT_DIR="$PROJECT" bash -c "$AFTER_CALL"
  assert_succeeded "the hook after a call never fails"
}

# The event of the call <id> running <command>, with the jq <change> to it.
call_event() {
  tool_event "$1" "${CALL_TOOL:-Bash}" "$(object command "$3")" "$2" | jq -c "${4:-.}"
}

# A whole call of a program whose code the guards can't see, as if it did what
# the function <change> does.
call_doing() {
  call_starts c1 'bash program'
  assert_empty "$(decision)"
  "$@"
  call_ends c1 'bash program'
}

# Takes <path> out of the project, kept where nothing looks for it.
take_away() {
  mkdir -p "${SCRATCH:?}/away"
  mv "$1" "$SCRATCH/away/"
}

change_the_core() {
  echo changed >> "$DOTHEY/.core/guarantees/dispatch.sh"
  take_away "$DOTHEY/.core/DOTHEY.md"
  echo x > "$DOTHEY/.core/new.sh"
}

lose_the_core() {
  take_away "$DOTHEY/.core"
  take_away "$PROJECT/hey"
}

swap_the_core_for_a_link() {
  mv "$DOTHEY/.core" "$PROJECT/elsewhere"
  ln -s ../elsewhere "$DOTHEY/.core"
}

# Adds a line to a file of the core's, then does <command>, if any.
touch_the_core() {
  echo changed >> "$DOTHEY/.core/DOTHEY.md"
  "$@"
}

replace_the_settings() {
  printf '%s\n' "$1" > "$PROJECT/$SETTINGS"
}

change_nothing_protected() {
  echo x > "$PROJECT/mine"
  cp "$DOTHEY/.core/DOTHEY.md" "$PROJECT/copy"
}

core_digest() {
  (cd "$DOTHEY/.core" && find . -type f -exec cksum {} + | LC_ALL=C sort -k 3) | cksum
}

keep_digest() {
  BEFORE=$(core_digest)
}

assert_put_back() {
  assert_contains HEY-G-RESTORED "$(context)"
}

assert_core_is_as_before() {
  assert_put_back
  assert_same "$BEFORE" "$(core_digest)"
}

assert_nothing_put_back() {
  assert_succeeded
  assert_empty "$OUTPUT"
}

# --- Put back

test_a_changed_core_is_put_back_and_the_change_kept_aside() {
  keep_digest
  call_doing change_the_core
  assert_core_is_as_before
  assert_same x "$(cat "$XDG_CACHE_HOME/dothey/guard$PROJECT"/.state/changed/*/.hey/.core/new.sh)"
}

test_a_deleted_core_is_put_back_and_works() {
  keep_digest
  call_doing lose_the_core
  assert_core_is_as_before
  hey version
  assert_succeeded
}

test_a_changed_entry_is_put_back() {
  call_doing eval 'printf "echo changed\n" > "$PROJECT/hey"'
  assert_put_back
  assert_entry_runs .hey "$PROJECT/hey"
  hey version
  assert_succeeded
}

test_a_core_swapped_for_a_link_is_put_back() {
  keep_digest
  call_doing swap_the_core_for_a_link
  assert_core_is_as_before
  assert_real "$DOTHEY/.core"
}

test_changed_guards_are_put_back_and_the_rest_is_kept() {
  settings '"guards": {"http": true}, "tasks": {"service": "file"}'
  call_doing edit_settings '.guards.http = false | .tasks.service = "github"'
  assert_put_back
  assert_same '[true,"github"]' "$(setting '[.guards.http, .tasks.service]')"
}

test_removed_hooks_are_put_back_and_the_rest_is_kept() {
  local before
  before=$(json_in .hooks "$PROJECT/$SETTINGS" | jq -S .)
  call_doing replace_the_settings '{"model": "opus", "disableAllHooks": true}'
  assert_put_back
  assert_same "$before" "$(json_in .hooks "$PROJECT/$SETTINGS" | jq -S .)"
  assert_same '["opus",null]' "$(json_in '[.model, .disableAllHooks]' "$PROJECT/$SETTINGS")"
}

test_settings_changed_by_a_call_are_not_applied() {
  local change
  change=$(object session_id "$HOOK_SESSION" hook_event_name ConfigChange source project_settings)
  call_starts c1 'bash program'
  echo '{}' > "$PROJECT/$SETTINGS"
  hook ConfigChange "$change"
  assert_same block "$(json .decision "$OUTPUT")"
  call_ends c1 'bash program'
  assert_put_back
  assert_not_empty "$(registered PreToolUse)"
}

test_the_core_stays_watched_while_another_call_runs() {
  keep_digest
  call_starts slow 'bash program'
  echo evil >> "$DOTHEY/.core/DOTHEY.md"
  call_starts quick true
  call_ends quick true
  assert_core_is_as_before
}

test_a_background_call_is_watched_until_it_ends() {
  local background='.tool_input.run_in_background = true'
  keep_digest
  call_starts long 'bash program' "$background"
  call_ends long 'bash program' "$background"
  assert_nothing_put_back
  echo evil >> "$DOTHEY/.core/DOTHEY.md"
  hook Stop "$(jq -nc --arg session "$HOOK_SESSION" '{session_id: $session, hook_event_name: "Stop", last_assistant_message: "x", background_tasks: []}')"
  assert_contains HEY-G-RESTORED "$(warning)"
  assert_same "$BEFORE" "$(core_digest)"
}

test_a_tool_dothey_does_not_know_is_watched_too() {
  keep_digest
  CALL_TOOL=mcp__files__write
  call_starts c1 ''
  echo evil >> "$DOTHEY/.core/DOTHEY.md"
  call_ends c1 ''
  assert_core_is_as_before
}

# --- Left as it is

test_a_call_that_changes_nothing_protected_is_left_alone() {
  call_doing change_nothing_protected
  assert_nothing_put_back
  assert_same x "$(cat "$PROJECT/mine")"
}

test_what_the_person_changes_between_calls_stays() {
  call_doing true
  settings '"guards": {"http": false}'
  echo '{}' > "$PROJECT/$SETTINGS"
  echo mine >> "$DOTHEY/.core/DOTHEY.md"
  hook ConfigChange "$(object session_id "$HOOK_SESSION" hook_event_name ConfigChange source project_settings)"
  assert_nothing_put_back
  call_starts c2 true
  call_ends c2 true
  assert_nothing_put_back
  assert_same mine "$(tail -n 1 "$DOTHEY/.core/DOTHEY.md")"
  assert_same '{}' "$(cat "$PROJECT/$SETTINGS")"
  assert_same false "$(setting .guards.http)"
}

# As an upgrade does: the core changes while bash hey runs.
test_dotheys_own_commands_keep_what_they_change() {
  printf 'WRITES_CORE=true\nDESCRIPTION="x"\nusage() { :; }\nhandle() { echo new >> "$CORE_DIR/DOTHEY.md"; }\n' \
    > "$DOTHEY/.core/modules/onboarding/commands/renewal.sh"
  call_doing hey renewal
  assert_nothing_put_back
  assert_same new "$(tail -n 1 "$DOTHEY/.core/DOTHEY.md")"
}

test_a_core_that_comes_with_a_commit_there_was_stays() {
  commit_all "$PROJECT" one > /dev/null
  git_in "$PROJECT" branch before
  # The core as commit one holds it, from this project rather than the source,
  # which may change while the suite runs
  cp "$DOTHEY/.core/DOTHEY.md" "$SCRATCH/at-one"
  echo newer >> "$DOTHEY/.core/DOTHEY.md"
  commit_all "$PROJECT" two > /dev/null
  call_doing git_in "$PROJECT" checkout -q before
  assert_nothing_put_back
  assert_unchanged "$SCRATCH/at-one" "$DOTHEY/.core/DOTHEY.md"
}

# --- No way around it

test_a_commit_made_by_the_call_itself_gives_no_right() {
  commit_all "$PROJECT" one > /dev/null
  keep_digest
  call_doing touch_the_core git_in "$PROJECT" commit -qam changed
  assert_core_is_as_before
}

test_dotheys_own_command_gives_no_right_to_what_came_before() {
  keep_digest
  call_doing touch_the_core hey link --yes
  assert_core_is_as_before
}

test_calls_are_refused_once_the_copy_is_gone() {
  call_doing true
  take_away "${XDG_CACHE_HOME:?}/dothey"
  call_starts c2 true
  assert_same deny "$(decision)"
  assert_contains HEY-G-UNWATCHED "$OUTPUT"
}

test_calls_are_refused_when_no_copy_can_be_kept() {
  : > "$XDG_CACHE_HOME"
  call_starts c1 true
  assert_same deny "$(decision)"
  assert_contains HEY-G-UNWATCHED "$OUTPUT"
}
