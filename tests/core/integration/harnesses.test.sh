# shellcheck shell=bash
# What each harness is given, in the place and format it reads, and how a
# harness is added, changed, or broken.

# @tags f001 f002 setup link

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"

# --- Every format at once

kit::several() {
  kit::only "$1" agents claude codex copilot cursor junie
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS" "$LINK_RULES"
}

# Agents of every kind, for four harnesses, one with instructions of its own.
scenario::many_harnesses() {
  owned_agent reviewer "Reviews changes." "You review code."
  owned_agent quoted '"Reviews: changes."'
  # shellcheck disable=SC1003
  owned_agent sly 'A "quote" \ and [table]' $'"""\n[evil]\nx = 1'
  printf 'You help.\n' > "$DOTHEY/Agents/plain.md"
  printf -- '---\nname: ../../escape\ndescription: x\n---\n\nx\n' > "$DOTHEY/Agents/safe.md"
  own_instructions .junie/AGENTS.md
  chosen codex copilot cursor junie
  link_all
}

test_agents_are_linked_as_they_are_where_the_format_is_dotheys() {
  outcome_of many_harnesses several
  assert_succeeded
  assert_links_to "$DOTHEY/Agents/reviewer.md" "$PROJECT/.cursor/agents/reviewer.md"
}

test_copilot_reads_each_agent_under_its_own_file_name() {
  outcome_of many_harnesses several
  assert_is_symlink "$PROJECT/.github/agents/reviewer.agent.md"
  assert_unchanged "$DOTHEY/Agents/reviewer.md" "$PROJECT/.github/agents/reviewer.agent.md"
}

test_codex_gets_each_agent_as_toml() {
  outcome_of many_harnesses several
  assert_holds 'name = "reviewer"' "$PROJECT/.codex/agents/reviewer.toml"
  assert_holds 'description = "Reviews changes."' "$PROJECT/.codex/agents/reviewer.toml"
  assert_holds 'developer_instructions = "You review code."' "$PROJECT/.codex/agents/reviewer.toml"
  assert_holds 'description = "Reviews: changes."' "$PROJECT/.codex/agents/quoted.toml"
  assert_holds 'name = "plain"' "$PROJECT/.codex/agents/plain.toml"
  assert_holds 'You help.' "$PROJECT/.codex/agents/plain.toml"
}

test_an_agents_text_cannot_break_out_of_its_toml() {
  outcome_of many_harnesses several
  # shellcheck disable=SC1003
  assert_holds 'description = "A \"quote\" \\ and [table]"' "$PROJECT/.codex/agents/sly.toml"
  assert_empty "$(grep -n '^\[evil\]' "$PROJECT/.codex/agents/sly.toml")"
}

test_an_agent_is_ported_under_its_file_name_whatever_it_calls_itself() {
  outcome_of many_harnesses several
  assert_file_exists "$PROJECT/.codex/agents/safe.toml"
  assert_empty "$(find "$PROJECT/.." -name 'escape*')"
}

test_harnesses_that_read_agents_skills_are_linked_there_only() {
  outcome_of many_harnesses several
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
  assert_absent "$PROJECT/.cursor/skills"
  assert_absent "$PROJECT/.github/skills"
  assert_absent "$PROJECT/.codex/skills"
}

test_a_harness_with_one_instructions_file_gets_dothey_in_it() {
  outcome_of many_harnesses several
  assert_holds "$OWN_LINE" "$PROJECT/.junie/AGENTS.md"
  assert_holds "<!-- dothey -->" "$PROJECT/.junie/AGENTS.md"
}

test_a_harness_not_chosen_gets_nothing() {
  outcome_of many_harnesses several
  assert_not_contains .claude "$(setting .links)"
  assert_absent "$PROJECT/.claude"
}

# --- Formats, with the two harnesses that don't read dotHey's

kit::ported() {
  kit::only "$1" agents codex copilot
  stub "$LINK_HOOKS" "$LINK_MOD_SKILLS" "$LINK_RULES" "$LINK_PRUNING"
}

test_the_map_names_agents_not_what_was_built_of_them() {
  outcome_of many_harnesses several
  assert_contains '".codex/agents/"' "$(setting '.links["@hey:Agents/*"]')"
  assert_contains '".github/agents/"' "$(setting '.links["@hey:Agents/*"]')"
  assert_not_contains .harnesses "$(setting .links)"
}

test_linking_keeps_ported_agents_current() {
  continue_from many_harnesses several
  owned_agent reviewer "Reviews every change."
  owned_agent tester "Writes tests."
  rm "${DOTHEY:?}/Agents/plain.md"
  link_all
  assert_succeeded
  assert_holds "Reviews every change." "$PROJECT/.codex/agents/reviewer.toml"
  assert_file_exists "$PROJECT/.codex/agents/tester.toml"
  assert_file_exists "$PROJECT/.github/agents/tester.agent.md"
  assert_absent "$PROJECT/.codex/agents/plain.toml"
  assert_absent "$PROJECT/.github/agents/plain.agent.md"
}

test_a_folder_decides_the_format_even_for_a_harness_never_set_up() {
  project::new ported
  owned_agent reviewer
  links "link:@hey:Agents/*->.codex/agents/->.github/agents/->.agents/agents/"
  link_all
  assert_succeeded
  assert_holds 'name = "reviewer"' "$PROJECT/.codex/agents/reviewer.toml"
  assert_absent "$PROJECT/.codex/agents/reviewer.md"
  assert_unchanged "$DOTHEY/Agents/reviewer.md" "$PROJECT/.github/agents/reviewer.agent.md"
  assert_links_to "$DOTHEY/Agents/reviewer.md" "$PROJECT/.agents/agents/reviewer.md"
}

test_centralizing_takes_agents_into_dotheys_format() {
  project::new ported
  mkdir -p "$PROJECT/.codex/agents" "$PROJECT/.github/agents"
  printf 'name = "mine"\ndescription = "Mine: \\"quoted\\"."\ndeveloper_instructions = """\nYou help.\nAlways."""\n' > "$PROJECT/.codex/agents/mine.toml"
  printf 'name = "half"\n' > "$PROJECT/.codex/agents/half.toml"
  printf -- '---\nname: helper\ndescription: Helps.\n---\n\nHelp.\n' > "$PROJECT/.github/agents/helper.agent.md"
  double_link 0
  hey setup --harness codex,copilot --type centralize --yes
  assert_succeeded
  assert_holds $'\nYou help.\nAlways.' "$DOTHEY/Agents/mine.md"
  assert_holds 'description: Helps.' "$DOTHEY/Agents/helper.md"
  # Moved: linking puts the harness's own copy there (many_harnesses)
  assert_absent "$PROJECT/.codex/agents/mine.toml"
  assert_absent "$PROJECT/.github/agents/helper.agent.md"
  # A file that's no agent is left
  assert_real "$PROJECT/.codex/agents/half.toml"
  assert_absent "$DOTHEY/Agents/half.md"
}

# --- When linking fails

test_a_setup_cut_short_is_still_to_apply() {
  project::new
  double_link 1
  hey setup --harness agents --yes
  assert_status 1
  assert_same apply "$(setting '.state.setup.pending[0]')"
  assert_same '["agents"]' "$(setting .state.setup.harnesses)"
  hey setup:done apply
  assert_status 4 "only setup clears it"
}

# --- Harnesses as data

# The harness <id>, a copy of <from>, with the jq <change> to its data.
new_harness() {
  local from="$1" id="$2" change="$3" place="$DOTHEY/.core/harnesses/$2" file
  cp -R "$DOTHEY/.core/harnesses/$from" "$place"
  for file in "$place"/*.sh; do
    sed "s/core\.harnesses\.$from\./core.harnesses.$id./g" "$file" > "$SCRATCH/renamed" && cp "$SCRATCH/renamed" "$file"
  done
  jq "$change" "$place/harness.json" > "$SCRATCH/data" && cp "$SCRATCH/data" "$place/harness.json"
}

test_a_new_folder_is_a_new_harness() {
  project::new
  new_harness agents acme '.name = "Acme" | .detect = [".acme/"] | .skills = ".acme/skills/"'
  mkdir "$PROJECT/.acme"
  hey adopt --scan --json
  assert_contains '"acme"' "$(json .detected "$OUTPUT")"
  core 'hey::use core.harnesses.harness; core.harnesses.harness::call acme rows'
  assert_contains .acme/skills "$OUTPUT"
}

test_a_broken_harness_is_named_and_the_rest_work() {
  project::new
  new_harness agents nameless '.name = null'
  new_harness agents broken .
  printf '{ not json' > "$DOTHEY/.core/harnesses/broken/harness.json"
  hey adopt --scan --json
  assert_same '["broken","nameless"]' "$(json '.invalid | sort' "$OUTPUT")"
  assert_same '["agents"]' "$(json '.harnesses | map(.id)' "$OUTPUT")"
}

test_a_harness_aimed_at_a_place_dothey_keeps_out_of_links_nothing_there() {
  local place index=0 ids=(agents)
  project::new
  mkdir "$PROJECT/.git"
  for place in ../outside/ .git/hooks/ .hey/inner/ .env; do
    index=$((index + 1))
    new_harness agents "aimed$index" ".skills = \"$place\""
    ids+=("aimed$index")
  done
  chosen "${ids[@]}"
  link_all
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
  assert_absent "$PROJECT/../outside"
  assert_empty "$(find "$PROJECT/.git" -mindepth 1)"
  assert_absent "$DOTHEY/inner"
  assert_absent "$PROJECT/.env"
}
