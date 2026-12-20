# shellcheck shell=bash
# Moving a dotHey in use to another place in the project.

# @tags f001

ONBOARDING=".core/modules/onboarding/skills/hey-onboarding"
PLACE=".agents/.hey"

scenario::relocated() {
  given hey setup --harness agents --yes
  hey relocate "$PLACE" --yes
}

# dotHey works from PLACE, and everything in the project leads there.
assert_relocated() {
  assert_succeeded
  assert_absent "$PROJECT/.hey"
  assert_links_to "$PROJECT/$PLACE/.core/system/bin/hey" "$PROJECT/hey"
  assert_links_to "$PROJECT/$PLACE/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_links_to "$PROJECT/$PLACE/$ONBOARDING" "$PROJECT/.agents/skills/hey-onboarding"
}

test_every_link_follows_dothey() {
  outcome_of relocated
  assert_relocated
  assert_empty "$(find "$PROJECT" -type l ! -exec test -e {} \; -print)"
}

test_its_instructions_name_the_new_place_once() {
  outcome_of relocated
  assert_holds "$PLACE/" "$PROJECT/$PLACE/AGENTS.md"
  assert_lacks .agents/.agents/ "$PROJECT/$PLACE/AGENTS.md"
}

test_commands_run_from_the_new_place() {
  continue_from relocated
  hey notes:create relocated
  assert_succeeded
  assert_file_exists "$PROJECT/$PLACE/Notes/n001--relocated.md"
  hey link -y
  assert_succeeded
}

test_setup_relocates_when_asked() {
  project::new
  mkdir "$PROJECT/.agents"
  run env SHELL=/bin/sh bash ./hey setup --harness agents --dir "$PLACE" --yes
  assert_relocated
  # The alias it suggests finds dotHey there
  assert_contains "echo $PLACE/.core/system/bin/hey" "$OUTPUT"
}

test_a_place_taken_or_outside_the_project_is_refused() {
  local place
  project::new
  mkdir -p "$PROJECT/$PLACE"
  : > "$PROJECT/$PLACE/keep"
  for place in "$PLACE" ../outside .git/hey .hey/inner "$SCRATCH/elsewhere"; do
    hey relocate "$place" --yes
    assert_status 2 "$place"
    assert_file_exists "$DOTHEY/.core/system/boot.sh"
  done
  assert_same keep "$(ls -A "$PROJECT/$PLACE")"
  assert_absent "$SCRATCH/outside"
  assert_absent "$SCRATCH/elsewhere"
}
