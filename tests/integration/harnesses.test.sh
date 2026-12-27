# shellcheck shell=bash
# What each harness is given, in the place and format it reads, and how a
# harness is added, changed, or broken.

# @tags f001 f002

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"

# --- Every format at once

kit::several() {
  kit::only "$1" agents claude codex copilot cursor junie kiro opencode zed
}

# Agents of every kind, for six harnesses, two with instructions of their own.
scenario::many_harnesses() {
  owned_agent reviewer "Reviews changes." "You review code."
  owned_agent quoted '"Reviews: changes."'
  # shellcheck disable=SC1003
  owned_agent sly 'A "quote" \ and [table]' $'"""\n[evil]\nx = 1'
  printf 'You help.\n' > "$DOTHEY/Agents/plain.md"
  printf -- '---\nname: ../../escape\ndescription: x\n---\n\nx\n' > "$DOTHEY/Agents/safe.md"
  own_instructions .rules
  own_instructions .junie/AGENTS.md
  hey setup --harness codex,copilot,cursor,junie,opencode,zed --yes
}

test_agents_are_linked_as_they_are_where_the_format_is_dotheys() {
  outcome_of many_harnesses several
  assert_succeeded
  assert_links_to "$DOTHEY/Agents/reviewer.md" "$PROJECT/.cursor/agents/reviewer.md"
  assert_links_to "$DOTHEY/Agents/reviewer.md" "$PROJECT/.opencode/agents/reviewer.md"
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
  local file
  outcome_of many_harnesses several
  for file in .rules .junie/AGENTS.md; do
    assert_holds "$OWN_LINE" "$PROJECT/$file"
    assert_holds "<!-- dothey -->" "$PROJECT/$file"
  done
}

test_a_harness_not_chosen_gets_nothing() {
  outcome_of many_harnesses several
  assert_not_contains .claude "$(setting .links)"
  assert_not_contains .kiro "$(setting .links)"
  assert_absent "$PROJECT/.claude"
  assert_absent "$PROJECT/.kiro"
}

# --- Formats, with the two harnesses that don't read dotHey's

kit::ported() {
  kit::only "$1" agents codex copilot
}

scenario::ported() {
  owned_agent reviewer "Reviews changes."
  owned_agent gone
  hey setup --harness codex,copilot --yes
}

test_the_map_names_agents_not_what_was_built_of_them() {
  outcome_of ported ported
  assert_same '[".codex/agents/",".github/agents/"]' "$(setting '.links["@hey:Agents/*"] | sort')"
  assert_not_contains .harnesses "$(setting .links)"
}

test_linking_keeps_ported_agents_current() {
  continue_from ported ported
  owned_agent reviewer "Reviews every change."
  owned_agent tester "Writes tests."
  rm "$DOTHEY/Agents/gone.md"
  hey link -y
  assert_succeeded
  assert_holds "Reviews every change." "$PROJECT/.codex/agents/reviewer.toml"
  assert_file_exists "$PROJECT/.codex/agents/tester.toml"
  assert_file_exists "$PROJECT/.github/agents/tester.agent.md"
  assert_absent "$PROJECT/.codex/agents/gone.toml"
  assert_absent "$PROJECT/.github/agents/gone.agent.md"
}

test_what_was_built_goes_with_the_last_row_that_uses_it() {
  continue_from ported ported
  edit_settings 'del(.links["@hey:Agents/*"], .links["@dotheyAgents"])'
  hey link -y
  assert_succeeded
  assert_absent "$DOTHEY/.harnesses/codex"
  assert_absent "$PROJECT/.codex/agents/reviewer.toml"
}

test_a_folder_decides_the_format_even_for_a_harness_never_set_up() {
  project::new ported
  owned_agent reviewer
  links "link:@hey:Agents/*->.codex/agents/->.github/agents/->.agents/agents/"
  hey link -y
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
  hey setup --harness codex,copilot --type centralize --yes
  assert_succeeded
  assert_holds $'\nYou help.\nAlways.' "$DOTHEY/Agents/mine.md"
  assert_holds 'developer_instructions = "You help.\nAlways."' "$PROJECT/.codex/agents/mine.toml"
  assert_links_to "$DOTHEY/.harnesses/codex/agents/mine.toml" "$PROJECT/.codex/agents/mine.toml"
  assert_unchanged "$DOTHEY/Agents/helper.md" "$PROJECT/.github/agents/helper.agent.md"
  # A file that's no agent is left
  assert_real "$PROJECT/.codex/agents/half.toml"
  assert_absent "$DOTHEY/Agents/half.md"
}

# --- When building fails

# Codex's renderer made to fail, as a broken harness script would.
failing_codex() {
  printf '\ncore.harnesses.codex.harness::agents_render() { return 1; }\n' >> "$DOTHEY/.core/harnesses/codex/harness.sh"
}

test_a_failed_build_leaves_its_rows_as_they_were_and_links_the_rest() {
  continue_from ported ported
  failing_codex
  owned_agent tester
  edit_settings '.links["@hey:SECURITY.md"] = ["security.md"]'
  hey link -y
  assert_status 1
  assert_file_exists "$PROJECT/.codex/agents/reviewer.toml"
  assert_absent "$PROJECT/.codex/agents/tester.toml"
  assert_links_to "$DOTHEY/SECURITY.md" "$PROJECT/security.md"
}

test_a_setup_cut_short_is_still_to_apply_until_it_runs_whole() {
  project::new ported
  owned_agent reviewer
  cp "$DOTHEY/.core/harnesses/codex/harness.sh" "$SCRATCH/codex.sh"
  failing_codex
  hey setup --harness codex --yes
  assert_status 1
  assert_same apply "$(setting '.state.setup.pending[0]')"
  assert_same '["codex"]' "$(setting .state.setup.harnesses)"
  hey setup:done apply
  assert_status 4 "only setup clears it"
  cp "$SCRATCH/codex.sh" "$DOTHEY/.core/harnesses/codex/harness.sh"
  hey setup --harness codex --yes
  assert_succeeded
  assert_same '["context"]' "$(setting .state.setup.pending)"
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

test_two_harnesses_wanting_one_folder_in_two_formats_fail_only_its_rows() {
  project::new ported
  owned_agent reviewer
  new_harness copilot rival '.agents = {"dir": ".codex/agents/", "file": "{name}.agent.md"}'
  links "link:@hey:Agents/*->.codex/agents/" "link:@hey:RULES.md->rules.md"
  hey link -y
  assert_status 1
  assert_absent "$PROJECT/.codex/agents"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/rules.md"
}

test_a_new_folder_is_a_new_harness() {
  project::new
  new_harness agents acme '.name = "Acme" | .detect = [".acme/"] | .skills = ".acme/skills/"'
  mkdir "$PROJECT/.acme"
  hey adopt --scan --json
  assert_contains '"acme"' "$(json .detected "$OUTPUT")"
  given hey setup --harness acme --yes
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.acme/skills/hey-core-onboarding"
}

test_a_broken_harness_is_named_and_the_rest_work() {
  project::new
  new_harness agents nameless '.name = null'
  new_harness agents broken .
  printf '{ not json' > "$DOTHEY/.core/harnesses/broken/harness.json"
  hey adopt --scan --json
  assert_same '["broken","nameless"]' "$(json '.invalid | sort' "$OUTPUT")"
  assert_same '["agents"]' "$(json '.harnesses | map(.id)' "$OUTPUT")"
  hey setup --harness agents --yes
  assert_succeeded
}

test_a_harness_aimed_at_a_place_dothey_keeps_out_of_links_nothing_there() {
  local place index=0 ids=agents
  project::new
  mkdir "$PROJECT/.git"
  for place in ../outside/ .git/hooks/ .hey/inner/ .env; do
    index=$((index + 1))
    new_harness agents "aimed$index" ".skills = \"$place\""
    ids="$ids,aimed$index"
  done
  hey setup --harness "$ids" --yes
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.agents/skills/hey-core-onboarding"
  assert_absent "$PROJECT/../outside"
  assert_empty "$(find "$PROJECT/.git" -mindepth 1)"
  assert_absent "$DOTHEY/inner"
  assert_absent "$PROJECT/.env"
}
