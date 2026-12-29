# shellcheck shell=bash
# The project's rules, loaded from each harness's own rules folder: linked
# where the folder reads Markdown as it is, built where it needs its own
# frontmatter, and taken back once a file is no rule (f012).

# @tags f012 context link

# A top-level context file <name> with the frontmatter <lines> and <body>.
context_file() {
  printf -- '---\nname: %s\n%b\n---\n\n%s\n' "$1" "$2" "$3" > "$DOTHEY/$1"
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

# --- Scenarios

# Rules changed after setup, in a folder that takes Markdown as it is: one
# more, one skipped, two no longer rules, two that are none of the project's
# own rule files, and the row an older setup wrote for them.
scenario::rules_linked() {
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS"
  # Linked while they were rules
  ln -s ../../.hey/DESIGN.md "$PROJECT/.claude/rules/DESIGN.md"
  ln -s ../../.hey/OFF.md "$PROJECT/.claude/rules/OFF.md"
  context_file DESIGN.md "description: Design." Body.
  context_file OFF.md "description: Off.\ntype: rule\nignore: true" Body.
  context_file NEW.md "description: New.\ntype: rule" Body.
  printf -- '---\nname: x\ndescription: x\ntype: rule\n---\n\nBody.\n' | tee "$PROJECT/../outside.md" > "$DOTHEY/Notes/n001--x.md"
  ln -s ../../outside.md "$DOTHEY/OUT.md"
  edit_settings '.links["@dotheyRules"] = [".claude/rules/"] | .links.skip["@hey:TESTING.md"] = [".claude/rules/TESTING.md"]'
  link_all
}

kit::rule_builders() {
  kit::only "$1" agents kiro antigravity copilot cursor
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS"
}

# The harnesses whose rules need a frontmatter of theirs, with a rule whose
# own tries to turn its copy off.
scenario::rules_built() {
  context_file DESIGN.md "description: x\ntype: rule\ninclusion: manual" Body.
  chosen kiro antigravity copilot cursor
  link_all
}

# <harness> has rule <name>, under the frontmatter that always loads it.
assert_rule_built() {
  local copy
  copy=$(rule_at "$1" "$2")
  assert_file_exists "$copy"
  assert_same "$(needed_front "$1")" "$(front_of "$copy")"
  assert_same "$(body_of "$DOTHEY/$2.md")" "$(body_of "$copy")"
}

# --- Golden

test_claude_code_gets_each_rule_linked_and_no_other_context() {
  outcome_of claude claude
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
  assert_links_to "$DOTHEY/SECURITY.md" "$PROJECT/.claude/rules/SECURITY.md"
  assert_links_to "$DOTHEY/STANDARDS.md" "$PROJECT/.claude/rules/STANDARDS.md"
  assert_links_to "$DOTHEY/TESTING.md" "$PROJECT/.claude/rules/TESTING.md"
  assert_links_to "$DOTHEY/USER.md" "$PROJECT/.claude/rules/USER.md"
  assert_absent "$PROJECT/.claude/rules/PRODUCT.md"
}

test_a_file_newly_marked_a_rule_is_linked_by_the_next_link() {
  outcome_of rules_linked claude_set_up
  assert_succeeded
  assert_links_to "$DOTHEY/NEW.md" "$PROJECT/.claude/rules/NEW.md"
}

formats_of_their_own() {
  bashunit::data_set kiro
  bashunit::data_set antigravity
  bashunit::data_set copilot
}

# @data_provider formats_of_their_own
test_a_harness_with_a_format_of_its_own_gets_a_copy_that_always_loads() {
  outcome_of rules_built rule_builders
  assert_rule_built "$1" RULES
}

test_a_built_copy_follows_its_rule_and_goes_with_it() {
  continue_from rules_built rule_builders
  assert_file_exists "$(rule_at kiro DESIGN)"
  printf '\n- CHANGED\n' >> "$DOTHEY/RULES.md"
  context_file DESIGN.md "description: Design." Body.
  link_all
  assert_succeeded
  assert_rule_built kiro RULES
  assert_absent "$(rule_at kiro DESIGN)"
}

# --- Edge

test_a_skipped_rule_is_not_linked() {
  outcome_of rules_linked claude_set_up
  assert_absent "$PROJECT/.claude/rules/TESTING.md"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/.claude/rules/RULES.md"
}

test_a_file_that_stops_being_a_rule_or_is_ignored_is_taken_out() {
  outcome_of rules_linked claude_set_up
  assert_absent "$PROJECT/.claude/rules/DESIGN.md"
  assert_absent "$PROJECT/.claude/rules/OFF.md"
}

test_a_harness_whose_format_is_unconfirmed_gets_nothing_in_its_folder() {
  outcome_of rules_built rule_builders
  assert_succeeded
  assert_absent "$PROJECT/.cursor/rules/RULES.md"
  assert_absent "$PROJECT/.cursor/rules/RULES.mdc"
}

test_a_persons_own_file_in_the_rules_folder_is_kept() {
  continue_from claude claude
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS"
  rm "${PROJECT:?}/.claude/rules/RULES.md"
  printf 'mine\n' > "$PROJECT/.claude/rules/RULES.md"
  link_all
  assert_real "$PROJECT/.claude/rules/RULES.md"
  assert_same mine "$(cat "$PROJECT/.claude/rules/RULES.md")"
}

# --- Adversarial

test_a_rule_that_leads_out_of_the_project_and_a_record_are_not_linked() {
  outcome_of rules_linked claude_set_up
  assert_succeeded
  assert_absent "$PROJECT/.claude/rules/OUT.md"
  assert_absent "$PROJECT/.claude/rules/n001--x.md"
}

test_a_rules_own_frontmatter_cannot_turn_its_copy_off() {
  outcome_of rules_built rule_builders
  assert_rule_built kiro DESIGN
}
