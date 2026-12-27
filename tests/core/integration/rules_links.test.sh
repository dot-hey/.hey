# shellcheck shell=bash
# The project's rules, loaded from each harness's own rules folder: linked
# where the folder reads Markdown as it is, built where it needs its own
# frontmatter, and taken back once a file is no rule (f012).

# @tags f012

# A top-level context file <name> with the frontmatter <lines> and <body>.
context_file() {
  printf -- '---\nname: %s\n%b\n---\n\n%s\n' "$1" "$2" "$3" > "$DOTHEY/$1"
}

# A project of every harness, set up for <harness>.
set_up_for() {
  project::new full
  given hey setup --harness "$1" --yes
}

# The body of <file>, without its frontmatter.
body_of() {
  awk 'NR == 1 && /^---$/ { front = 1; next } front && /^---$/ { front = 0; next } !front' "$1"
}

# The frontmatter of <file>, without its fences.
front_of() {
  awk 'NR == 1 && /^---$/ { front = 1; next } front && /^---$/ { exit } front' "$1"
}

# The frontmatter <harness>'s rules folder needs, as its harness.json declares it.
needed_front() {
  jq -r '.rules.frontmatter[]' "$DOTHEY/.core/harnesses/$1/harness.json"
}

# Where rule <name> lands for <harness>: its rules folder, named as declared.
rule_at() {
  local data="$DOTHEY/.core/harnesses/$1/harness.json" file
  file=$(jq -r '.rules.file // "{name}.md"' "$data")
  printf '%s/%s%s' "$PROJECT" "$(jq -r .rules.dir "$data")" "${file//\{name\}/$2}"
}

# --- Golden

test_claude_code_gets_each_rule_linked_into_its_rules_folder() {
  outcome_of claude claude
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
  assert_links_to "$DOTHEY/SECURITY.md" "$PROJECT/.claude/rules/SECURITY.md"
  assert_links_to "$DOTHEY/STANDARDS.md" "$PROJECT/.claude/rules/STANDARDS.md"
  assert_links_to "$DOTHEY/TESTING.md" "$PROJECT/.claude/rules/TESTING.md"
}

test_setup_keeps_no_rules_row_in_the_links() {
  outcome_of claude claude
  assert_empty "$(setting '.links["@dotheyRules"] // empty')"
}

test_the_persons_preferences_are_linked_as_a_rule() {
  outcome_of claude claude
  assert_links_to "$DOTHEY/USER.md" "$PROJECT/.claude/rules/USER.md"
}

test_context_that_is_no_rule_is_not_linked() {
  outcome_of claude claude
  assert_absent "$PROJECT/.claude/rules/PRODUCT.md"
  assert_absent "$PROJECT/.claude/rules/TECHSTACK.md"
}

test_a_file_newly_marked_a_rule_is_linked_by_the_next_link() {
  continue_from claude claude
  context_file DESIGN.md "description: Design.\ntype: rule" Body.
  hey link -y
  assert_succeeded
  assert_links_to "$DOTHEY/DESIGN.md" "$PROJECT/.claude/rules/DESIGN.md"
}

test_kiro_gets_a_copy_that_always_loads() {
  set_up_for kiro
  assert_file_exists "$(rule_at kiro RULES)"
  assert_same "$(needed_front kiro)" "$(front_of "$(rule_at kiro RULES)")"
  assert_same "$(body_of "$DOTHEY/RULES.md")" "$(body_of "$(rule_at kiro RULES)")"
}

test_antigravity_gets_a_copy_that_always_loads() {
  set_up_for antigravity
  assert_same "$(needed_front antigravity)" "$(front_of "$(rule_at antigravity RULES)")"
  assert_same "$(body_of "$DOTHEY/RULES.md")" "$(body_of "$(rule_at antigravity RULES)")"
}

test_copilot_gets_a_copy_named_and_scoped_to_every_file() {
  set_up_for copilot
  assert_same "$(needed_front copilot)" "$(front_of "$(rule_at copilot RULES)")"
  assert_same "$(body_of "$DOTHEY/RULES.md")" "$(body_of "$(rule_at copilot RULES)")"
}

test_a_built_copy_follows_its_rule_on_the_next_link() {
  set_up_for kiro
  printf '\n- CHANGED\n' >> "$DOTHEY/RULES.md"
  hey link -y
  assert_succeeded
  assert_same "$(body_of "$DOTHEY/RULES.md")" "$(body_of "$(rule_at kiro RULES)")"
}

# --- Edge

test_a_rules_row_an_older_setup_wrote_links_each_rule_once() {
  continue_from claude claude
  edit_settings '.links["@dotheyRules"] = [".claude/rules/"]'
  hey link -y
  assert_succeeded
  assert_links_to "$DOTHEY/TESTING.md" "$PROJECT/.claude/rules/TESTING.md"
}

test_setup_drops_a_rules_row_an_older_setup_wrote() {
  continue_from claude claude
  edit_settings '.links["@dotheyRules"] = [".claude/rules/"]'
  hey setup --harness claude --yes
  assert_succeeded
  assert_empty "$(setting '.links["@dotheyRules"] // empty')"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
}

test_a_skipped_rule_is_not_linked() {
  continue_from claude claude
  edit_settings '.links.skip["@hey:TESTING.md"] = [".claude/rules/TESTING.md"]'
  hey link -y
  assert_succeeded
  assert_absent "$PROJECT/.claude/rules/TESTING.md"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
}

test_a_file_that_stops_being_a_rule_is_taken_out() {
  continue_from claude claude
  context_file DESIGN.md "description: Design.\ntype: rule" Body.
  given hey link -y
  assert_links_to "$DOTHEY/DESIGN.md" "$PROJECT/.claude/rules/DESIGN.md"
  context_file DESIGN.md "description: Design." Body.
  hey link -y
  assert_succeeded
  assert_absent "$PROJECT/.claude/rules/DESIGN.md"
}

test_an_ignored_rule_is_taken_out() {
  continue_from claude claude
  context_file DESIGN.md "description: Design.\ntype: rule" Body.
  given hey link -y
  assert_links_to "$DOTHEY/DESIGN.md" "$PROJECT/.claude/rules/DESIGN.md"
  context_file DESIGN.md "description: Design.\ntype: rule\nignore: true" Body.
  hey link -y
  assert_absent "$PROJECT/.claude/rules/DESIGN.md"
}

test_a_built_copy_is_taken_out_with_its_rule() {
  set_up_for kiro
  context_file DESIGN.md "description: Design.\ntype: rule" Body.
  given hey link -y
  assert_file_exists "$(rule_at kiro DESIGN)"
  context_file DESIGN.md "description: Design." Body.
  hey link -y
  assert_absent "$(rule_at kiro DESIGN)"
}

test_a_harness_whose_format_is_unconfirmed_gets_nothing_in_its_folder() {
  set_up_for cursor
  assert_succeeded
  assert_absent "$PROJECT/.cursor/rules/RULES.md"
  assert_absent "$PROJECT/.cursor/rules/RULES.mdc"
}

test_a_persons_own_file_in_the_rules_folder_is_kept() {
  project::new claude
  mkdir -p "$PROJECT/.claude/rules"
  printf 'mine\n' > "$PROJECT/.claude/rules/RULES.md"
  hey setup --harness claude --yes
  assert_real "$PROJECT/.claude/rules/RULES.md"
  assert_same mine "$(cat "$PROJECT/.claude/rules/RULES.md")"
}

# --- Adversarial

test_a_rule_that_leads_out_of_the_project_is_not_linked() {
  continue_from claude claude
  printf -- '---\nname: OUT.md\ndescription: x\ntype: rule\n---\n\nOutside.\n' > "$SCRATCH/outside.md"
  ln -s "$SCRATCH/outside.md" "$DOTHEY/OUT.md"
  hey link -y
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
  assert_absent "$PROJECT/.claude/rules/OUT.md"
}

test_a_record_marked_a_rule_is_not_linked() {
  continue_from claude claude
  printf -- '---\nname: x\ndescription: x\ntype: rule\n---\n\nBody.\n' > "$DOTHEY/Notes/n001--x.md"
  hey link -y
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
  assert_absent "$PROJECT/.claude/rules/n001--x.md"
}

test_a_rules_own_frontmatter_cannot_turn_its_copy_off() {
  set_up_for kiro
  context_file DESIGN.md "description: x\ntype: rule\ninclusion: manual" Body.
  hey link -y
  assert_same "$(needed_front kiro)" "$(front_of "$(rule_at kiro DESIGN)")"
}
