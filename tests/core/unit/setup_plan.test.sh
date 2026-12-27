# shellcheck shell=bash
# The rows setup plans for the links map: the chosen harnesses' are its own,
# every other one is the user's.

# @tags f001 f002

kit::shared_folder() {
  kit::only "$1" agents codex
}

# Plans the map for the <chosen> harnesses, and writes it.
plan_for() {
  core 'hey::use core.modules.setup.service
    core.modules.setup.service::harnesses
    core.modules.setup.service::plan_map "$1" "$SETUP_IDS"
    core.modules.setup.service::write_map "$SETUP_ROWS"' "$1"
  assert_succeeded
}

test_the_chosen_harnesss_rows_are_added_beside_the_users() {
  project::new claude
  links "link:@hey:AGENTS.md->AGENTS.md" "link:@hey:RULES.md->rules.md" "link:@dotheySkills->.claude/mine/"
  plan_for claude
  assert_same '["rules.md"]' "$(setting '.links["@hey:RULES.md"]')"
  assert_same '[".claude/mine/",".claude/skills/"]' "$(setting '.links["@dotheySkills"] | sort')"
}

test_planning_the_same_choice_again_changes_nothing() {
  local before
  project::new claude
  own_instructions CLAUDE.md
  mkdir "$DOTHEY/Skills"
  own_skill .hey/Skills/mine
  plan_for "agents claude"
  before=$(setting .links)
  assert_contains '"@hey:Skills/*"' "$before"
  plan_for "agents claude"
  assert_same "$before" "$(setting .links)"
}

test_a_skip_holds_for_what_a_chosen_harness_wants() {
  project::new claude
  links "link:@hey:AGENTS.md->AGENTS.md" "skip:@dotheySkills->.claude/skills/"
  plan_for claude
  assert_same '[".claude/skills/"]' "$(setting '.links.skip["@dotheySkills"]')"
  assert_empty "$(setting '.links["@dotheySkills"]')"
}

test_a_harness_dropped_and_chosen_again_gets_its_rows_back() {
  local before
  project::new claude
  plan_for claude
  before=$(setting .links)
  plan_for agents
  assert_not_contains .claude/ "$(setting .links)"
  assert_same '{}' "$(setting .links.skip)"
  plan_for claude
  assert_same "$before" "$(setting .links)"
}

test_a_folder_another_chosen_harness_reads_stays() {
  project::new shared_folder
  plan_for "agents codex"
  plan_for agents
  assert_same '[".agents/skills/"]' "$(setting '.links["@dotheySkills"]')"
}

test_agents_md_is_appended_to_one_of_the_projects_own() {
  project::new
  links "link:@hey:AGENTS.md->AGENTS.md"
  own_instructions AGENTS.md
  plan_for agents
  assert_empty "$(setting '.links["@hey:AGENTS.md"]')"
  assert_same '["AGENTS.md"]' "$(setting '.links.append["@hey:AGENTS.md"]')"
}

test_a_row_for_a_place_the_harness_no_longer_reads_is_the_users() {
  project::new
  plan_for agents
  jq '.skills = ".agents/tools/"' "$DOTHEY/.core/harnesses/agents/harness.json" > "$SCRATCH/data"
  cp "$SCRATCH/data" "$DOTHEY/.core/harnesses/agents/harness.json"
  plan_for agents
  assert_same '[".agents/skills/",".agents/tools/"]' "$(setting '.links["@dotheySkills"] | sort')"
}

# --- What's left for the agent

pending_for() {
  core 'hey::use core.modules.setup.service; core.modules.setup.service::pending "$1" "$2"' "$@"
}

test_the_context_is_left_to_the_agent_until_its_ready() {
  project::new
  pending_for parallel ""
  assert_same context "$OUTPUT"
  edit_settings '.state.isReady = true'
  pending_for parallel ""
  assert_empty "$OUTPUT"
}

test_what_the_agent_finished_is_not_left_again() {
  local rows=$'-\tinstructions\tCLAUDE.md\t9\n-\tunsure\tIDEAS.md\t9'
  project::new
  pending_for centralize "$rows"
  assert_same "context split:CLAUDE.md unsure:IDEAS.md verify" "$(joined <<< "$OUTPUT")"
  edit_settings '.state.setup = {done: ["unsure:IDEAS.md"]}'
  pending_for centralize "$rows"
  assert_same "context split:CLAUDE.md verify" "$(joined <<< "$OUTPUT")"
}
