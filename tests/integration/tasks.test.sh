# shellcheck shell=bash

TASK_FILE="Tasks/t001--write-tests.md"

set_up() {
  project::new
  settings '"tasks": {"service": "file"}'
}

scenario::three_tasks() {
  settings '"tasks": {"service": "file"}'
  given hey tasks:create First
  given hey tasks:create Second
  given hey tasks:create Third
  hey tasks:doing t002
}

test_a_task_is_kept_in_a_file_through_its_life() {
  hey tasks:create "Write tests" --description "Cover the kernel."
  assert_contains t001 "$OUTPUT"
  assert_holds "Cover the kernel." "$DOTHEY/$TASK_FILE"
  hey tasks:doing t001
  assert_succeeded
  assert_holds "status: doing" "$DOTHEY/$TASK_FILE"
  hey tasks:update 1 --title "Write more tests" --done-when "- [x] kernel"
  assert_succeeded
  assert_holds "title: Write more tests" "$DOTHEY/$TASK_FILE"
  assert_holds "- [x] kernel" "$DOTHEY/$TASK_FILE"
  assert_holds "Cover the kernel." "$DOTHEY/$TASK_FILE"
}

test_a_list_is_filtered_by_status() {
  outcome_of three_tasks
  hey tasks:list --status doing --json
  assert_same Second "$(json '.tasks[].title' "$OUTPUT")"
  hey tasks:list --status "done" --json
  assert_same 0 "$(json .total "$OUTPUT")"
}

test_a_list_comes_in_pages() {
  outcome_of three_tasks
  hey tasks:list --json --limit 2
  assert_same '[["First","Second"],2]' "$(json '[[.tasks[].title], .nextPage]' "$OUTPUT")"
  hey tasks:list --json --limit 2 --page 2
  assert_same '[["Third"],null]' "$(json '[[.tasks[].title], .nextPage]' "$OUTPUT")"
  hey tasks:list --limit 2 --page 9
  assert_succeeded
  assert_empty "$OUTPUT"
}

test_a_plain_list_is_one_tabbed_row_per_task() {
  hey tasks:list --plain
  assert_succeeded
  assert_empty "$OUTPUT"
  given hey tasks:create First
  hey tasks:list --plain
  assert_same $'t001\ttodo\tFirst' "$(cut -f1,2,5 <<< "$OUTPUT")"
}

test_a_task_is_shown_for_people_and_as_json() {
  hey tasks:create Second --json
  assert_same t001 "$(json .id "$OUTPUT")"
  hey tasks:get t001 --no-pager
  assert_contains "id: t001" "$OUTPUT"
  hey tasks:get t001 --json
  assert_same '["Second","todo"]' "$(json '[.title, .status]' "$OUTPUT")"
}

test_wrong_usage_changes_nothing() {
  given hey tasks:create "Write tests"
  cp "$DOTHEY/$TASK_FILE" "$SCRATCH/before"
  hey tasks:update t001 "Positional title"
  assert_status 2
  hey tasks:list -n 1
  assert_status 2
  hey tasks:doing t999
  assert_status 4
  assert_unchanged "$SCRATCH/before" "$DOTHEY/$TASK_FILE"
}

test_a_task_is_deleted_by_a_person_only() {
  given hey tasks:create "Write tests"
  hey tasks:delete t001
  assert_status 5
  assert_file_exists "$DOTHEY/$TASK_FILE"
}

# --- Where tasks are kept

test_tasks_wait_for_their_service_to_be_chosen() {
  settings '"tasks": {"service": ""}'
  hey tasks:list
  assert_status 5
  assert_contains tasks:initialize "$ERRORS"
  hey tasks:initialize
  assert_status 2
  hey tasks:initialize --service nope
  assert_status 2
  AI_AGENT=some-agent hey tasks:initialize --service file
  assert_succeeded
  assert_same file "$(setting .tasks.service)"
  hey tasks:list
  assert_succeeded
}

test_github_tasks_need_their_repository() {
  settings '"tasks": {"service": "github"}'
  bashunit::spy gh
  hey tasks:list
  assert_status 1
  assert_contains githubRepo "$ERRORS"
  settings '"tasks": {"service": "github", "githubRepo": "acme/repo"}'
  hey tasks:list
  assert_succeeded
  assert_have_been_called gh
}
