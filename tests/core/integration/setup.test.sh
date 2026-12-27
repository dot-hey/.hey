# shellcheck shell=bash
# bash hey setup, with Claude Code and the generic harness: what it links,
# what it leaves alone, and what it takes back.

# @tags f001 f002 f003

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"

# --- In an empty project

test_the_chosen_harness_reads_dothey() {
  outcome_of claude claude
  assert_succeeded
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.claude/skills/hey-core-onboarding"
}

# Claude Code reads AGENTS.md where the project has no CLAUDE.md
test_no_claude_md_is_made_where_the_project_has_none() {
  outcome_of claude claude
  assert_succeeded
  assert_absent "$PROJECT/CLAUDE.md"
  assert_absent "$PROJECT/.claude/CLAUDE.md"
  assert_empty "$(setting '.links.append["@harness:claude:imports/CLAUDE.md"]')"
}

# @tag f006
test_claudes_mod_is_linked_as_a_plugin() {
  outcome_of claude claude
  assert_links_to "$DOTHEY/.core/harnesses/claude/plugin" "$PROJECT/.claude/skills/dothey"
}

test_the_choice_is_recorded_as_state_with_what_is_left() {
  outcome_of claude claude
  assert_same '{"harnesses":["claude"],"type":"parallel","pending":["context"]}' "$(setting '.state.setup | {harnesses, type, pending}')"
  assert_empty "$(setting .setup)"
}

test_only_the_chosen_harness_gets_rows_in_the_map() {
  outcome_of claude claude
  assert_same '[".claude/skills/"]' "$(setting '.links["@dotheySkills"]')"
  assert_same '{}' "$(setting .links.skip)"
}

# --- The hey entry

# The entry as earlier releases made it: a link into dotHey's core.
entry_as_a_link() {
  project::new
  rm -f "$PROJECT/hey"
  ln -s .hey/.core/system/bin/hey "$PROJECT/hey"
}

test_setup_turns_an_entry_linked_into_the_core_into_its_script() {
  entry_as_a_link
  hey setup --harness agents --yes
  assert_succeeded
  assert_entry_runs .hey "$PROJECT/hey"
}

test_setup_leaves_a_hey_of_the_projects_own_alone() {
  project::new
  printf '#!/usr/bin/env bash\nexec bash .hey/.core/system/bin/hey "$@" # ours\n' > "$PROJECT/hey"
  hey setup --harness agents --yes
  assert_succeeded
  assert_holds "# ours" "$PROJECT/hey"
}

test_migrate_turns_an_entry_linked_into_the_core_into_its_script() {
  entry_as_a_link
  edit_settings '.state.migrations -= ["0003-entry-wrapper"]'
  hey migrate -y
  assert_succeeded
  assert_entry_runs .hey "$PROJECT/hey"
}

test_migrate_leaves_a_hey_of_the_projects_own_alone() {
  project::new
  printf '#!/usr/bin/env bash\nexec bash .hey/.core/system/bin/hey "$@" # ours\n' > "$PROJECT/hey"
  edit_settings '.state.migrations -= ["0003-entry-wrapper"]'
  hey migrate -y
  assert_succeeded
  assert_holds "# ours" "$PROJECT/hey"
}

# --- Beside what the project has (parallel)

scenario::beside_own() {
  own_instructions CLAUDE.md
  own_skill .claude/skills/mine
  printf '# Ideas\n' > "$PROJECT/IDEAS.md"
  links "link:@hey:AGENTS.md->AGENTS.md" "link:@hey:RULES.md->rules.md"
  hey setup --harness claude --type parallel --yes
}

test_the_projects_own_files_stay_where_they_are() {
  outcome_of beside_own claude
  assert_succeeded
  assert_real "$PROJECT/CLAUDE.md"
  assert_holds "$OWN_LINE" "$PROJECT/CLAUDE.md"
  assert_holds @AGENTS.md "$PROJECT/CLAUDE.md"
  assert_real "$PROJECT/.claude/skills/mine"
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.claude/skills/hey-core-onboarding"
}

test_docs_it_cannot_place_are_left_to_the_agent() {
  outcome_of beside_own claude
  assert_same '["context","unsure:IDEAS.md"]' "$(setting .state.setup.pending)"
}

test_the_users_rows_are_kept() {
  outcome_of beside_own claude
  assert_same '["rules.md"]' "$(setting '.links["@hey:RULES.md"]')"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/rules.md"
}

test_running_it_again_changes_nothing() {
  continue_from beside_own claude
  given hey setup:done unsure:IDEAS.md
  cp "$DOTHEY/hey.json" "$SCRATCH/settings"
  cp "$PROJECT/CLAUDE.md" "$SCRATCH/instructions"
  cp "$PROJECT/$SETTINGS" "$SCRATCH/hooks"
  hey setup --harness claude --yes
  assert_succeeded
  assert_unchanged "$SCRATCH/settings" "$DOTHEY/hey.json"
  assert_unchanged "$SCRATCH/instructions" "$PROJECT/CLAUDE.md"
  assert_unchanged "$SCRATCH/hooks" "$PROJECT/$SETTINGS"
  core 'hey::use framework.helpers.json; framework.helpers.json::duplicate_keys "$(cat "$SETTINGS_FILE")"'
  assert_empty "$OUTPUT"
}

test_it_appends_to_the_files_the_project_uses() {
  project::new claude
  own_instructions AGENTS.md
  own_instructions .claude/CLAUDE.md
  hey setup --harness claude --yes
  assert_succeeded
  assert_real "$PROJECT/AGENTS.md"
  assert_holds "$OWN_LINE" "$PROJECT/AGENTS.md"
  assert_holds "<!-- dothey" "$PROJECT/AGENTS.md"
  assert_empty "$(setting '.links["@hey:AGENTS.md"]')"
  assert_holds @../AGENTS.md "$PROJECT/.claude/CLAUDE.md"
  assert_absent "$PROJECT/CLAUDE.md"
}

# A harness's instructions file the project removed is never made again:
# its agents read AGENTS.md instead
test_a_removed_claude_md_is_not_made_again() {
  project::new claude
  own_instructions CLAUDE.md
  given hey setup --harness claude --yes
  rm "$PROJECT/CLAUDE.md"
  hey link -y
  assert_succeeded
  assert_absent "$PROJECT/CLAUDE.md"
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
}

test_a_link_into_a_missing_claude_md_is_not_made() {
  continue_from claude claude
  edit_settings '.links["@hey:AGENTS.md"] += ["CLAUDE.md"]'
  hey link -y
  assert_succeeded
  assert_absent "$PROJECT/CLAUDE.md"
}

# --- Moving it into dotHey (centralize)

# Own skills: one alone, one in both harnesses, one that differs between them,
# one named as dotHey's, and one linked from elsewhere.
scenario::centralized() {
  own_instructions CLAUDE.md
  own_skill .claude/skills/mine
  own_skill .claude/skills/hey-core-onboarding
  own_skill .agents/skills/twice
  own_skill .claude/skills/twice
  own_skill .agents/skills/differs
  own_skill .claude/skills/differs
  printf 'changed\n' >> "$PROJECT/.claude/skills/differs/SKILL.md"
  mkdir "$PROJECT/../elsewhere"
  ln -s ../../../elsewhere "$PROJECT/.claude/skills/away"
  printf '{}\n' > "$PROJECT/.mcp.json"
  printf '{"model": "opus"}\n' > "$PROJECT/$SETTINGS"
  printf '# Ideas\n' > "$PROJECT/IDEAS.md"
  hey setup --harness agents,claude --type centralize --yes
}

test_own_skills_move_into_dothey_for_every_chosen_harness() {
  outcome_of centralized claude
  assert_succeeded
  assert_file_exists "$DOTHEY/Skills/mine/SKILL.md"
  assert_links_to "$DOTHEY/Skills/mine" "$PROJECT/.claude/skills/mine"
  assert_links_to "$DOTHEY/Skills/mine" "$PROJECT/.agents/skills/mine"
  assert_same centralize "$(setting .state.setup.type)"
}

test_a_skill_found_twice_moves_once() {
  outcome_of centralized claude
  assert_same SKILL.md "$(ls -A "$DOTHEY/Skills/twice")"
  assert_links_to "$DOTHEY/Skills/twice" "$PROJECT/.agents/skills/twice"
  assert_links_to "$DOTHEY/Skills/twice" "$PROJECT/.claude/skills/twice"
}

test_a_copy_that_differs_stays_and_is_named() {
  outcome_of centralized claude
  assert_links_to "$DOTHEY/Skills/differs" "$PROJECT/.agents/skills/differs"
  assert_real "$PROJECT/.claude/skills/differs"
  assert_contains .claude/skills/differs "$ERRORS"
}

test_a_skill_named_as_dotheys_stays_and_is_named() {
  outcome_of centralized claude
  assert_real "$PROJECT/.claude/skills/hey-core-onboarding"
  assert_absent "$DOTHEY/Skills/hey-core-onboarding"
  assert_contains .claude/skills/hey-core-onboarding "$OUTPUT$ERRORS"
}

test_a_link_out_of_the_project_stays_as_it_is() {
  outcome_of centralized claude
  assert_same ../../../elsewhere "$(readlink "$PROJECT/.claude/skills/away")"
  assert_absent "$DOTHEY/Skills/away"
}

test_settings_and_mcp_files_are_never_moved() {
  outcome_of centralized claude
  assert_real "$PROJECT/.mcp.json"
  assert_real "$PROJECT/$SETTINGS"
  assert_same opus "$(json_in .model "$PROJECT/$SETTINGS")"
}

test_centralizing_leaves_the_split_and_a_check_to_the_agent() {
  outcome_of centralized claude
  assert_same '["context","split:CLAUDE.md","unsure:IDEAS.md","verify"]' "$(setting .state.setup.pending)"
  assert_file_exists "$DOTHEY/Skills/.gitkeep"
  assert_file_exists "$DOTHEY/Agents/.gitkeep"
}

test_the_agent_marks_what_it_finished() {
  continue_from centralized claude
  hey setup:done split:CLAUDE.md
  assert_succeeded
  assert_same '[["context","unsure:IDEAS.md","verify"],["split:CLAUDE.md"]]' "$(setting '.state.setup | [.pending, .done]')"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey setup:done split:NOPE.md
  assert_status 4
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_the_agent_sees_the_choice_and_what_is_left() {
  continue_from centralized claude
  hey adopt --scan --json
  assert_same '{"harnesses":["agents","claude"],"type":"centralize","location":".hey","pending":["context","split:CLAUDE.md","unsure:IDEAS.md","verify"]}' \
    "$(json '.setup | {harnesses, type, location, pending}' "$OUTPUT")"
}

# --- Changing the choice

test_a_harness_dropped_takes_everything_of_its_own_back() {
  outcome_of claude_dropped claude
  assert_succeeded
  assert_empty "$(find "$PROJECT/.claude" -type l)"
  assert_same "$(printf '# Ours\n\n%s' "$OWN_LINE")" "$(cat "$PROJECT/CLAUDE.md")"
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
  assert_same '["agents"]' "$(setting .state.setup.harnesses)"
  assert_same '{}' "$(setting .links.skip)"
}

# --- Who agrees, and to what

# Nothing of setup's is on disk.
assert_not_set_up() {
  assert_absent "$PROJECT/.agents/skills/hey-core-onboarding"
  assert_absent "$PROJECT/.claude/skills/hey-core-onboarding"
  assert_empty "$(setting .state.setup)"
}

test_a_preview_shows_the_plan_by_folder_and_changes_nothing() {
  project::new claude
  own_instructions CLAUDE.md
  own_skill .claude/skills/mine
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey setup --type centralize --preview
  assert_succeeded
  assert_contains CLAUDE.md "$OUTPUT"
  assert_contains .claude/skills/ "$OUTPUT"
  assert_contains .hey/Skills/mine "$OUTPUT"
  assert_not_contains .claude/skills/hey-core-onboarding "$OUTPUT"
  assert_not_contains .agents/skills "$OUTPUT"
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
  assert_real "$PROJECT/.claude/skills/mine"
  assert_not_set_up
}

test_with_nobody_to_ask_it_never_applies_by_itself() {
  project::new
  hey setup
  assert_status 5
  HEY_INTERNAL_CALL="" hey setup --harness agents
  assert_succeeded
  HEY_INTERNAL_CALL="" HEY_NO_INPUT=1 hey setup --harness agents --yes
  assert_status 5
  assert_not_set_up
}

test_an_agent_may_apply_it_with_yes() {
  project::new
  HEY_INTERNAL_CALL="" AI_AGENT=1 hey setup --harness agents --yes
  assert_succeeded
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
}

test_a_choice_it_does_not_know_is_refused_with_the_valid_ones() {
  local flags
  project::new
  for flags in "--harness nope" "--harness ../../etc" "--harness agents --type merge"; do
    # shellcheck disable=SC2086
    hey setup $flags --yes
    assert_status 2 "$flags"
    assert_contains "$(case "$flags" in *--type*) echo centralize ;; *) echo agents ;; esac)" "$ERRORS" "$flags"
  done
  assert_not_set_up
}

test_dothey_may_live_in_agents_only_when_the_project_uses_it_for_more_than_skills() {
  project::new claude
  in_use() { core 'hey::use core.modules.setup.service; core.modules.setup.service::harnesses; core.modules.setup.service::agents_home_in_use && echo yes || echo no'; }
  own_skill .agents/skills/mine
  in_use
  assert_same no "$OUTPUT"
  : > "$PROJECT/.agents/mcp.json"
  in_use
  assert_same yes "$OUTPUT"
  rm "$PROJECT/.agents/mcp.json"
  mkdir "$PROJECT/.claude"
  ln -s ../.agents/skills "$PROJECT/.claude/skills"
  in_use
  assert_same yes "$OUTPUT"
}

# --- setup:tests

# @tag f008
test_the_projects_test_commands_are_recorded_in_place_of_the_ones_before() {
  project::new
  settings '"tests": {"commands": ["old"]}, "general": {"timezone": "UTC+2"}'
  hey setup:tests './check.sh --all' 'say "hi"' './check.sh --all'
  assert_succeeded
  assert_same '["./check.sh --all","say \"hi\""]' "$(setting .tests.commands)"
  assert_same UTC+2 "$(setting .general.timezone)"
}

# @tag f008
test_without_a_command_it_shows_those_recorded_and_changes_nothing() {
  project::new
  hey setup:tests --json
  assert_same '{"commands":[]}' "$OUTPUT"
  given hey setup:tests './check.sh'
  hey setup:tests --json
  assert_same '{"commands":["./check.sh"]}' "$OUTPUT"
  hey setup:tests
  assert_same ./check.sh "$OUTPUT"
}

# @tag f008
test_what_is_no_command_is_refused_and_the_recorded_ones_stay() {
  local command
  project::new
  given hey setup:tests './check.sh'
  for command in "" "   " $'a\nb' "$(printf 'x%.0s' $(seq 1 201))" --fast; do
    hey setup:tests npm "$command"
    assert_status 2 "$command"
  done
  assert_same '["./check.sh"]' "$(setting .tests.commands)"
}
