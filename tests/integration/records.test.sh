# shellcheck shell=bash
# The project's records: notes, xrays, features, decisions, and their
# frontmatter.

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

test_record_folders_ship_kept_and_not_ignored() {
  local folder
  core 'for folder in "$FEATURES_DIR" "$DECISIONS_DIR" "$NOTES_DIR" "$TASKS_DIR"; do echo "${folder#"$DOTHEY_ROOT"/}"; done'
  assert_line_count 4 "$OUTPUT"
  for folder in $OUTPUT; do
    assert_file_exists "$SOURCE_DIR/$folder/.gitkeep"
    assert_empty "$(git -C "$REPOSITORY_DIR" check-ignore "$SOURCE_NAME/$folder/.gitkeep")"
  done
}

# --- Decisions

test_a_decision_links_those_it_comes_from() {
  record_decision "keep it simple" --status accepted
  record_decision "use bash" --influenced-by 1
  assert_holds "[d001](d001--keep-it-simple.md)" "$DOTHEY/Decisions/d002--use-bash.md"
  hey decisions:create dangling --statement x --explanation y --influenced-by 42
  assert_status 2
  assert_absent "$DOTHEY/Decisions/d003--dangling.md"
}

test_a_status_change_is_dated() {
  local file="$DOTHEY/Decisions/d001--first.md"
  record_decision first
  record_decision second
  sed 's/^modified: .*/modified: earlier/' "$file" > "$SCRATCH/dated" && cp "$SCRATCH/dated" "$file"
  hey decisions:update 1 --status superseded --by 2
  assert_succeeded
  assert_holds "status: superseded by [d002](d002--second.md)" "$file"
  assert_lacks "modified: earlier" "$file"
}

test_a_status_is_given_by_its_flag_and_never_by_itself() {
  record_decision first
  hey decisions:update 1 accepted
  assert_status 2
  hey decisions:update 1 --status superseded --by 1
  assert_status 1
  hey decisions:update 1 --status accepted
  assert_succeeded
  assert_holds "status: accepted" "$DOTHEY/Decisions/d001--first.md"
}

test_what_a_decision_touches_is_found() {
  record_decision "first rule"
  record_decision "second rule" --influenced-by 1
  given hey features:create login --description "Session cookies." --related-project-decisions "- [d001](../Decisions/d001--first-rule.md)"
  hey decisions:citers 1
  assert_contains d002--second-rule.md "$OUTPUT"
  hey decisions:citers 9
  assert_status 4
  hey decisions:impact 1
  assert_contains f001--login.md "$OUTPUT"
  hey decisions:impact --term "cookies,nothing-like-this"
  assert_contains f001--login.md "$OUTPUT"
}

test_a_link_to_a_missing_decision_fails_the_check() {
  record_decision "first rule"
  record_decision "second rule" --influenced-by 1
  hey decisions:check
  assert_succeeded
  rm "$DOTHEY/Decisions/d001--first-rule.md"
  hey decisions:check
  assert_status 1
  assert_contains d002--second-rule.md "$OUTPUT$ERRORS"
}

test_decision_commands_answer_in_json() {
  hey decisions:create json --statement "We json." --explanation "Because." --json
  assert_same '["d001--json",".hey/Decisions/d001--json.md"]' "$(json '[.id, .path]' "$OUTPUT")"
  hey decisions:check --json
  assert_same '[]' "$(json .broken "$OUTPUT")"
  hey decisions:impact 1 --term json --json
  assert_contains d001--json.md "$(json '.terms[].path' "$OUTPUT")"
  assert_same '[]' "$(json .features "$OUTPUT")"
}

# --- Frontmatter

test_frontmatter_is_shown_for_people_and_as_json() {
  given hey xrays:create "Shown" --description 'A "quoted" one.'
  given hey notes:create bare
  hey frontmatter:show Xrays
  assert_contains x001--shown.md "$OUTPUT"
  hey frontmatter:show Xrays --json
  assert_same '["shown","A \"quoted\" one."]' "$(json '.[0].frontmatter | [.name, .description]' "$OUTPUT")"
  hey frontmatter:show Notes --json
  assert_same '[null]' "$(json 'map(.frontmatter)' "$OUTPUT")"
}

# A top-level doc <name> with the frontmatter <lines>.
doc_with() {
  printf -- '---\nname: %s\n%b\n---\n\nBody.\n' "$1" "$2" > "$DOTHEY/$1"
}

test_a_survey_leaves_out_what_is_switched_off() {
  doc_with SHOWN.md "description: x"
  doc_with OFF.md "description: x\nignore: true"
  hey frontmatter:show . --json
  assert_succeeded
  assert_contains ./SHOWN.md "$(json '.[].file' "$OUTPUT")"
  assert_not_contains ./OFF.md "$(json '.[].file' "$OUTPUT")"
}

test_a_survey_for_people_leaves_out_what_is_switched_off() {
  doc_with OFF.md "description: x\nignore: true"
  hey frontmatter:show .
  assert_succeeded
  assert_not_contains OFF.md "$OUTPUT"
}

test_a_survey_with_all_shows_what_is_switched_off_too() {
  doc_with OFF.md "description: x\nignore: true"
  hey frontmatter:show . --all --json
  assert_succeeded
  assert_same true "$(json '.[] | select(.file == "./OFF.md") | .frontmatter.ignore' "$OUTPUT")"
}

test_a_file_named_is_shown_even_when_switched_off() {
  doc_with OFF.md "description: x\nignore: true"
  hey frontmatter:show OFF.md --json
  assert_succeeded
  assert_same '["OFF.md"]' "$(json '[.[].file]' "$OUTPUT")"
}

test_only_ignore_true_switches_a_file_off() {
  doc_with KEPT.md "description: x\nignore: false"
  doc_with ALSO.md "description: ignore: true"
  hey frontmatter:show . --json
  assert_contains ./KEPT.md "$(json '.[].file' "$OUTPUT")"
  assert_contains ./ALSO.md "$(json '.[].file' "$OUTPUT")"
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
