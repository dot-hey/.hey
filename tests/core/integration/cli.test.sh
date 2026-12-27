# shellcheck shell=bash
# bash hey itself: what it lists, how it reads its arguments, and how it
# answers a person, an agent, and a script.

# @tags f003

RELEASE="1.2.0"
COMMIT="4d342b097ba4acf1850d6caab9d63a52cea45457"

set_up() {
  project::new
}

# --- The listing

test_every_command_is_listed_but_the_hidden_ones() {
  local file name expected
  expected=$(
    for file in "$SOURCE_DIR"/.core/{system,modules}/*/commands; do
      [ ! -d "$file" ] || (cd "$file" && grep -rL '^HIDDEN=true$' --include='*.sh' . | sed 's|^\./||; s|\.sh$||; s|/|:|g')
    done | LC_ALL=C sort
  )
  hey --json
  assert_succeeded
  assert_same "$expected" "$(json '.commands[].name' "$OUTPUT" | LC_ALL=C sort)"
  name=$(json '.commands[].name' "$OUTPUT")
  hey
  assert_same "$name" "$(awk '/^Commands:/ { on = 1; next } /^[A-Z]/ { on = 0 } on && NF { print $1 }' <<< "$OUTPUT")"
}

test_a_module_behind_a_feature_flag_is_off_until_turned_on() {
  settings '"featureFlags": {}'
  hey
  assert_not_contains release:create "$OUTPUT"
  hey release:create 1.0.0
  assert_status 5
  core 'kernel::reserved_names'
  assert_contains release "$OUTPUT"
  settings '"featureFlags": {"release": true}'
  hey
  assert_contains release:create "$OUTPUT"
}

# --- The version

test_the_version_is_the_release_installed() {
  edit_settings ".state.version = \"$RELEASE\" | .state.commit = \"$COMMIT\""
  hey -v
  assert_same "dotHey $RELEASE" "$OUTPUT"
  hey
  assert_contains "dotHey (v$RELEASE)" "$OUTPUT"
  hey version --json
  assert_same "{\"version\":\"$RELEASE\",\"commit\":\"$COMMIT\"}" "$OUTPUT"
}

test_what_is_no_release_reads_as_unreleased() {
  local version
  for version in '' latest '1.0.0\u001b[31m'; do
    edit_settings ".state.version = \"$version\""
    hey -v
    assert_same "dotHey (unreleased)" "$OUTPUT" "[$version]"
  done
  hey version --json
  assert_same '{"version":null,"commit":null}' "$OUTPUT"
}

# --- Arguments and exit statuses

test_the_exit_status_tells_wrong_usage_from_what_is_missing() {
  local expected arguments
  while IFS='|' read -r expected arguments; do
    # shellcheck disable=SC2086
    hey $arguments
    assert_status "$expected" "$arguments"
  done <<'CASES'
2|nothing:here
2|../escape
2|notes:create a b
2|tasks:get t001 --nope
2|tasks:list --order=sideways
2|plugins:update
0|plugins:update --all
4|plugins:update nobody/here
4|tasks:get t999
4|decisions:update 9 --status accepted
4|frontmatter:show Nowhere
CASES
}

test_a_typo_suggests_the_closest_command() {
  hey notes:creat
  assert_status 2
  assert_contains notes:create "$ERRORS"
}

test_an_old_name_still_runs_but_is_not_listed() {
  given hey notes:create listed
  hey scan:frontmatter Notes
  assert_succeeded
  assert_contains Notes/n001--listed.md "$OUTPUT"
  hey
  assert_not_contains scan:frontmatter "$OUTPUT"
}

test_the_entry_passes_every_argument_on_from_anywhere() {
  assert_entry_runs .hey "$PROJECT/hey"
  run bash -c 'cd / && bash "$1" notes:create "two words"' _ "$PROJECT/hey"
  assert_succeeded
  assert_file_exists "$DOTHEY/Notes/n001--two-words.md"
}

test_it_runs_through_a_link_and_only_in_bash() {
  ln -s "$PROJECT/hey" "$PROJECT/second"
  run bash ./second --version
  assert_succeeded
  run sh ./hey --version
  assert_status 1
}

# --- JSON

test_an_error_under_json_is_json_on_stderr() {
  hey tasks:list --bogus --json
  assert_status 2
  assert_empty "$OUTPUT"
  assert_same '["USAGE",2,"bash hey tasks:list --help"]' "$(json '.error | [.code, .exitCode, .run]' "$ERRORS")"
}

test_a_command_without_json_says_so() {
  hey plugins:new acme/x --json
  assert_status 2
  assert_contains --json "$(json .error.message "$ERRORS")"
}

test_under_json_stderr_holds_nothing_but_json() {
  printf '{not json' > "$DOTHEY/.core/harnesses/agents/harness.json"
  hey adopt --scan --json
  assert_succeeded
  assert_same agents "$(json '.invalid[]' "$OUTPUT")"
  assert_not_empty "$(json .warning "$ERRORS")"
  HEY_INTERNAL_CALL="" hey notes:create idea --json
  assert_same n001--idea "$(json .id "$OUTPUT")"
  assert_contains "bash hey setup" "$(json .notice.run "$ERRORS")"
}

# --- Who runs it

test_an_agent_is_told_to_hand_over_what_needs_a_person() {
  local person
  settings '"release": {"remotes": {"github": "https://github.com/acme/repo.git"}}'
  hey release:token github
  person="$ERRORS"
  assert_contains "bash hey release:token github" "$person"
  hey --agent release:token github
  assert_contains "bash hey release:token github" "$ERRORS"
  assert_not_same "$person" "$ERRORS"
  AI_AGENT=some-agent hey release:token github
  assert_contains "bash hey release:token github" "$ERRORS"
  assert_not_same "$person" "$ERRORS"
}

test_yes_applies_nothing_with_nobody_to_agree() {
  HEY_INTERNAL_CALL="" hey link -y
  assert_status 5
  HEY_INTERNAL_CALL="" CI=true hey link -y
  assert_status 5
  HEY_INTERNAL_CALL="" hey --no-input link -y
  assert_status 5
  assert_absent "$PROJECT/AGENTS.md"
}

test_a_person_is_pointed_at_setup_until_it_ran() {
  HEY_INTERNAL_CALL="" hey notes:create idea
  assert_succeeded
  assert_contains "bash hey setup" "$ERRORS"
  # A blank line keeps it apart from what the command says
  assert_empty "$(tail -n 1 "$SCRATCH/stderr")"
  ready_settings
  HEY_INTERNAL_CALL="" hey notes:create other
  assert_succeeded
  assert_not_contains "bash hey setup" "$ERRORS"
}

test_colors_follow_force_color_and_no_color() {
  run env -u NO_COLOR FORCE_COLOR=1 bash ./hey --help
  assert_contains $'\033[' "$OUTPUT"
  run env -u NO_COLOR CLICOLOR_FORCE=1 bash ./hey --help
  assert_contains $'\033[' "$OUTPUT"
  run env NO_COLOR=1 FORCE_COLOR=1 bash ./hey --help
  assert_not_contains $'\033[' "$OUTPUT"
}

# --- Migrations

test_a_pending_migration_comes_first_and_runs_once() {
  pending_migration 0000-sample 'echo ran >> "$DOTHEY_ROOT/migrated"'
  hey notes:create idea
  assert_status 5
  assert_contains "bash hey migrate" "$ERRORS"
  hey migrate -y
  assert_succeeded
  hey migrate -y
  assert_succeeded
  assert_same ran "$(cat "$DOTHEY/migrated")"
  assert_contains 0000-sample "$(setting .state.migrations)"
  hey notes:create idea
  assert_succeeded
}

test_a_migration_needs_someone_to_agree() {
  pending_migration 0000-sample ': > "$DOTHEY_ROOT/migrated"'
  HEY_INTERNAL_CALL="" hey migrate -y
  assert_status 5
  HEY_INTERNAL_CALL="" hey migrate
  assert_status 5
  assert_absent "$DOTHEY/migrated"
}

test_a_failing_migration_stops_the_rest_unrecorded() {
  local before
  before=$(setting .state.migrations)
  pending_migration 9998-broken 'hey::raise "Could not convert."; return 1'
  pending_migration 9999-after ': > "$DOTHEY_ROOT/migrated"'
  hey migrate -y
  assert_status 1
  assert_contains 9998-broken "$ERRORS"
  assert_absent "$DOTHEY/migrated"
  assert_same "$before" "$(setting .state.migrations)"
}

test_migrate_if_pending_is_silent_with_nothing_to_do() {
  hey migrate --if-pending
  assert_succeeded
  assert_empty "$OUTPUT$ERRORS"
}

# 0001: the rule files dotHey shipped get their type.
# @tag f004
test_the_rule_files_are_marked_unless_their_user_chose() {
  printf -- '---\nname: RULES.md\ndescription: Rules.\n---\n\nBody.\n' > "$DOTHEY/RULES.md"
  printf -- '---\nname: STANDARDS.md\ndescription: S.\ntype: context\n---\n\nBody.\n' > "$DOTHEY/STANDARDS.md"
  rm "$DOTHEY/SECURITY.md"
  edit_settings '.state.migrations = []'
  hey migrate -y
  assert_succeeded
  assert_holds $'\ntype: rule\n' "$DOTHEY/RULES.md"
  assert_holds Body. "$DOTHEY/RULES.md"
  assert_holds $'\ntype: context\n' "$DOTHEY/STANDARDS.md"
  assert_absent "$DOTHEY/SECURITY.md"
}
