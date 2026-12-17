# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

type_of() {
  core "hey::use framework.helpers.frontmatter; framework.helpers.frontmatter::field '$DOTHEY/$1' type"
  printf '%s' "$OUTPUT"
}

# Golden

test_the_migration_marks_the_rule_files() {
  printf -- '---\nname: RULES.md\ndescription: Rules.\n---\n\nBody.\n' > "$DOTHEY/RULES.md"
  core "hey::save_state migrations '[]'"
  hey migrate -y
  assert_success
  assert_equal "$(type_of RULES.md)" "rule"
  assert_contains "$(cat "$DOTHEY/RULES.md")" "Body."
}

# Edge

test_the_migration_keeps_a_type_the_user_set() {
  printf -- '---\nname: STANDARDS.md\ndescription: S.\ntype: context\n---\n\nBody.\n' > "$DOTHEY/STANDARDS.md"
  core "hey::save_state migrations '[]'"
  hey migrate -y
  assert_success
  assert_equal "$(type_of STANDARDS.md)" "context"
}

test_the_migration_skips_a_missing_file() {
  rm -f "$DOTHEY/SECURITY.md"
  core "hey::save_state migrations '[]'"
  hey migrate -y
  assert_success
  assert_no_file "$DOTHEY/SECURITY.md"
}
