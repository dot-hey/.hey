# shellcheck shell=bash
# bash hey adopt --scan: what the project already holds.

# @tags f001

# Every kind of thing a project may hold before dotHey comes.
scenario::lived_in() {
  local outside="$PROJECT/../outside"
  own_instructions CLAUDE.md
  own_skill .claude/skills/mine
  printf '{}\n' | tee "$PROJECT/.mcp.json" > "$PROJECT/$SETTINGS"
  printf '# Ideas\n' | tee "$PROJECT/IDEAS.md" "$PROJECT/QUALITY.md" > "$PROJECT/README.md"
  printf 'SECRET_KEY=%s\n' "$(fake_secret)" > "$PROJECT/.env"
  mkdir "$outside"
  printf -- '---\nname: spy\n---\n' > "$outside/spy.md"
  ln -s "$outside" "$PROJECT/.claude/agents"
  given hey link -y
  hey adopt --scan --json
}

# The paths of <kind>.
found() {
  json ".items[] | select(.kind == \"$1\") | .path" "$OUTPUT" | joined --sorted
}

test_each_thing_is_found_once_by_its_kind() {
  outcome_of lived_in claude
  assert_succeeded
  assert_same CLAUDE.md "$(found instructions)"
  assert_same .claude/skills/mine "$(found skill)"
  assert_same .mcp.json "$(found mcp)"
  assert_same "$SETTINGS" "$(found setting)"
}

test_other_top_level_docs_are_unsure_but_for_the_readme() {
  outcome_of lived_in claude
  assert_same "IDEAS.md QUALITY.md" "$(found unsure)"
}

test_dotheys_links_are_not_the_projects() {
  outcome_of lived_in claude
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_not_contains AGENTS.md "$(json '.items[].path' "$OUTPUT")"
}

test_the_env_is_never_read() {
  outcome_of lived_in claude
  assert_not_contains "$(fake_secret)" "$OUTPUT$ERRORS"
  assert_not_contains .env "$(json '.items[].path' "$OUTPUT")"
}

test_a_link_is_not_followed_out_of_the_project() {
  outcome_of lived_in claude
  assert_not_contains spy "$OUTPUT"
}

test_a_blank_project_holds_nothing() {
  project::new claude
  hey adopt --scan --json
  assert_same '{"items":[],"detected":[],"setup":{"harnesses":[],"type":null}}' \
    "$(json '{items, detected, setup: (.setup | {harnesses, type})}' "$OUTPUT")"
}

test_a_harness_is_detected_only_by_places_of_its_own() {
  project::new claude
  own_skill .agents/skills/mine
  hey adopt --scan --json
  assert_same '["agents"]' "$(json .detected "$OUTPUT")"
  : > "$PROJECT/CLAUDE.local.md"
  hey adopt --scan --json
  assert_same '["agents","claude"]' "$(json '.detected | sort' "$OUTPUT")"
}

test_folders_holding_only_dotheys_links_detect_nothing() {
  continue_from claude claude
  rm "$PROJECT/$SETTINGS"
  hey adopt --scan --json
  assert_succeeded
  assert_same '[]' "$(json .detected "$OUTPUT")"
}
