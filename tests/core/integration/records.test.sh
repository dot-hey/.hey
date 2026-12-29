# shellcheck shell=bash
# The project's records: notes, xrays, features, decisions, and their
# frontmatter.

# @tags records

set_up() {
  project::new
}

record_decision() {
  given hey decisions:create "$1" --statement "We $1." --explanation "Because." "${@:2}"
}

# --- Notes, xrays, features

test_notes_are_numbered_in_order_and_named_when_unnamed() {
  given hey notes:create
  hey notes:create "Cache idea"
  assert_contains Notes/n002--cache-idea.md "$OUTPUT"
  assert_file_exists "$DOTHEY/Notes/n002--cache-idea.md"
  assert_matches '^n001--[a-z]+-[a-z]+\.md$' "$(cd "$DOTHEY/Notes" && ls n001*)"
}

test_an_xray_opens_from_its_template() {
  hey xrays:create "Adoption plan" --description "How dotHey moves in."
  assert_contains Xrays/x001--adoption-plan.md "$OUTPUT"
  assert_holds $'name: adoption-plan\ndescription: How dotHey moves in.\nstatus: open' "$DOTHEY/Xrays/x001--adoption-plan.md"
  assert_holds "# Adoption plan" "$DOTHEY/Xrays/x001--adoption-plan.md"
  hey xrays:create "No description"
  assert_status 2
}

test_a_feature_is_built_from_its_template() {
  hey features:create "Password reset" --description "Lets a user reset a password." --specification "Given a user"
  assert_succeeded
  assert_holds "description: Lets a user reset a password." "$DOTHEY/Features/f001--password-reset.md"
  assert_holds "Given a user" "$DOTHEY/Features/f001--password-reset.md"
}

# --- Decisions

# Two decisions, the second from the first, and a feature that cites it.
scenario::decided() {
  given record_decision "first rule"
  given record_decision "second rule" --influenced-by 1
  hey features:create login --description "Session cookies." --related-project-decisions "- [d001](../Decisions/d001--first-rule.md)"
}

test_a_decision_links_those_it_comes_from() {
  continue_from decided
  assert_holds "[d001](d001--first-rule.md)" "$DOTHEY/Decisions/d002--second-rule.md"
  hey decisions:create dangling --statement x --explanation y --influenced-by 42
  assert_status 2
  assert_absent "$DOTHEY/Decisions/d003--dangling.md"
}

test_a_status_change_is_dated_and_never_points_at_itself() {
  local file
  continue_from decided
  file="$DOTHEY/Decisions/d001--first-rule.md"
  sed 's/^modified: .*/modified: earlier/' "$file" > "$SCRATCH/dated" && cp "$SCRATCH/dated" "$file"
  hey decisions:update 1 --status superseded --by 1
  assert_status 1
  hey decisions:update 1 --status superseded --by 2
  assert_succeeded
  assert_holds "status: superseded by [d002](d002--second-rule.md)" "$file"
  assert_lacks "modified: earlier" "$file"
}

test_what_a_decision_touches_is_found() {
  outcome_of decided
  hey decisions:citers 1
  assert_contains d002--second-rule.md "$OUTPUT"
  hey decisions:impact 1
  assert_contains f001--login.md "$OUTPUT"
}

test_a_link_to_a_missing_decision_fails_the_check() {
  continue_from decided
  hey decisions:check
  assert_succeeded
  rm "${DOTHEY:?}/Decisions/d001--first-rule.md"
  hey decisions:check
  assert_status 1
}

# --- Frontmatter

# A top-level doc <name> with the frontmatter <lines>.
doc_with() {
  printf -- '---\nname: %s\n%b\n---\n\nBody.\n' "$1" "$2" > "$DOTHEY/$1"
}

test_a_file_named_is_shown_even_when_switched_off() {
  doc_with OFF.md "description: x\nignore: true"
  hey frontmatter:show OFF.md --json
  assert_succeeded
  assert_same '["OFF.md"]' "$(json '[.[].file]' "$OUTPUT")"
}

test_a_survey_leaves_out_what_only_ignore_true_switches_off() {
  doc_with OFF.md "description: x\nignore: true"
  doc_with KEPT.md "description: x\nignore: false"
  doc_with ALSO.md "description: ignore: true"
  hey frontmatter:show . --json
  assert_contains ./KEPT.md "$(json '.[].file' "$OUTPUT")"
  assert_contains ./ALSO.md "$(json '.[].file' "$OUTPUT")"
  assert_not_contains ./OFF.md "$(json '.[].file' "$OUTPUT")"
}

test_frontmatter_is_read_inside_dothey_only() {
  hey frontmatter:show ../..
  assert_status 1
  mkdir "$SCRATCH/elsewhere"
  printf -- '---\nname: spy\n---\n' > "$SCRATCH/elsewhere/spy.md"
  ln -s "$SCRATCH/elsewhere" "$DOTHEY/escape"
  hey frontmatter:show escape
  assert_status 1
  assert_not_contains spy "$OUTPUT"
}
