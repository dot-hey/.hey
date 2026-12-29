# shellcheck shell=bash
# Moving a dotHey in use to another place in the project.

# @tags f001 setup

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"
PLACE=".agents/.hey"

scenario::relocated() {
  chosen agents
  given link_all
  hey relocate "$PLACE" --yes
}

# dotHey works from PLACE, and everything in the project leads there.
assert_relocated() {
  assert_succeeded
  assert_absent "$PROJECT/.hey"
  assert_entry_runs "$PLACE" "$PROJECT/hey"
  assert_links_to "$PROJECT/$PLACE/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_links_to "$PROJECT/$PLACE/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
}

test_every_link_and_command_follows_dothey() {
  continue_from relocated
  assert_relocated
  assert_empty "$(find "$PROJECT" -type l ! -exec test -e {} \; -print)"
  hey notes:create relocated
  assert_succeeded
  assert_file_exists "$PROJECT/$PLACE/Notes/n001--relocated.md"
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
