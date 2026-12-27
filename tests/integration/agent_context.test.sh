# shellcheck shell=bash
# The person's preferences as a rule (f012): seeded so from USER.example.md,
# and marked so by a migration in a USER.md from an earlier release.

# @tags f012

MIGRATION="0004-user-rule-type"

set_up() {
  project::new
}

# The value of <field> in <file>'s frontmatter.
field_of() {
  awk -v key="$1" 'NR == 1 && /^---$/ { front = 1; next } front && /^---$/ { exit } front && index($0, key ": ") == 1 { print substr($0, length(key) + 3) }' "$2"
}

# The migration as not run yet, as in a project an earlier release set up.
pending() {
  edit_settings ".state.migrations -= [\"$MIGRATION\"]"
}

# --- Golden

test_a_seeded_users_md_is_a_rule() {
  rm -f "$DOTHEY/USER.md"
  hey link -y
  assert_succeeded
  assert_same rule "$(field_of type "$DOTHEY/USER.md")"
}

test_a_seeded_users_md_is_not_ignored() {
  rm -f "$DOTHEY/USER.md"
  hey link -y
  assert_empty "$(field_of ignore "$DOTHEY/USER.md")"
}

# --- Edge

test_migrate_marks_an_earlier_users_md_a_rule() {
  printf -- '---\nname: USER.md\ndescription: Mine.\n---\n\n- KEEP ME\n' > "$DOTHEY/USER.md"
  cp "$DOTHEY/USER.md" "$SCRATCH/before"
  pending
  hey migrate -y
  assert_succeeded
  assert_same rule "$(field_of type "$DOTHEY/USER.md")"
  assert_same "Mine." "$(field_of description "$DOTHEY/USER.md")"
  assert_same "$(grep -v '^type: ' "$DOTHEY/USER.md")" "$(cat "$SCRATCH/before")"
}

test_migrate_leaves_a_users_md_with_a_type_of_its_own() {
  printf -- '---\nname: USER.md\ndescription: Mine.\ntype: context\n---\n\nBody.\n' > "$DOTHEY/USER.md"
  cp "$DOTHEY/USER.md" "$SCRATCH/before"
  pending
  hey migrate -y
  assert_succeeded
  assert_unchanged "$SCRATCH/before" "$DOTHEY/USER.md"
}

test_migrate_leaves_a_users_md_without_frontmatter() {
  printf -- '- Just my notes.\n' > "$DOTHEY/USER.md"
  cp "$DOTHEY/USER.md" "$SCRATCH/before"
  pending
  hey migrate -y
  assert_succeeded
  assert_unchanged "$SCRATCH/before" "$DOTHEY/USER.md"
}

test_migrate_leaves_a_missing_users_md_missing() {
  rm -f "$DOTHEY/USER.md"
  pending
  hey migrate -y
  assert_succeeded
  assert_absent "$DOTHEY/USER.md"
}

# --- Adversarial

test_migrate_reads_only_the_frontmatter_for_the_type() {
  printf -- '---\nname: USER.md\ndescription: Mine.\n---\n\ntype: context\n' > "$DOTHEY/USER.md"
  pending
  hey migrate -y
  assert_succeeded
  assert_same rule "$(field_of type "$DOTHEY/USER.md")"
}

test_migrate_leaves_a_users_md_that_leads_out_of_the_project() {
  printf -- '---\nname: USER.md\ndescription: Mine.\n---\n\nBody.\n' > "$SCRATCH/outside.md"
  cp "$SCRATCH/outside.md" "$SCRATCH/before"
  rm -f "$DOTHEY/USER.md"
  ln -s "$SCRATCH/outside.md" "$DOTHEY/USER.md"
  pending
  hey migrate -y
  assert_unchanged "$SCRATCH/before" "$SCRATCH/outside.md"
}
