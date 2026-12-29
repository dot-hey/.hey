# shellcheck shell=bash
# bash hey link: what the links map says, on disk.

# @tags f002 link

ONBOARDING=".core/modules/onboarding/skills/hey-core-onboarding"

set_up() {
  project::new
}

# Every link in the project outside dotHey, with its target.
link_state() {
  find "$PROJECT" -path "$DOTHEY" -prune -o -type l -print | LC_ALL=C sort | while IFS= read -r link; do
    printf '%s -> %s\n' "${link#"$PROJECT"/}" "$(readlink "$link")"
  done
}

# --- The first time

scenario::linked() {
  hey link -y
}

test_the_first_link_puts_dothey_where_agents_read_it() {
  outcome_of linked
  assert_succeeded
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_file_exists "$DOTHEY/USER.md"
}

test_the_first_link_writes_the_map_for_its_user_to_change() {
  outcome_of linked
  assert_same '["AGENTS.md"]' "$(setting '.links["@hey:AGENTS.md"]')"
  assert_same "$(shipped_migrations | jq -c .)" "$(setting .state.migrations)"
}

test_linking_again_changes_nothing() {
  local before
  continue_from linked
  before=$(link_state)
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey link -y
  assert_succeeded
  assert_same "$before" "$(link_state)"
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
}

test_without_an_agreement_it_only_shows_the_plan() {
  local flag
  for flag in "" --preview; do
    hey link ${flag:+"$flag"}
    assert_succeeded "$flag"
  done
  hey link --json
  assert_contains '{"action":"link","origin":".hey/AGENTS.md","destination":"AGENTS.md"}' "$(json '.changes[]' "$OUTPUT")"
  assert_absent "$PROJECT/AGENTS.md"
}

test_the_projects_own_file_is_replaced_only_when_asked_and_kept_aside() {
  printf 'mine\n' > "$PROJECT/AGENTS.md"
  hey link -y
  assert_same mine "$(cat "$PROJECT/AGENTS.md")"
  hey link -y --overwrite
  assert_succeeded
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_same mine "$(cat "$PROJECT"/AGENTS.md.bak-*)"
}

# --- What the preview shows

scenario::previewed() {
  mkdir -p "$PROJECT/notes"
  printf 'mine\n' > "$PROJECT/taken.md"
  printf 'mine\n' > "$PROJECT/notes/a.md"
  printf 'mine\n' > "$PROJECT/notes/b.md"
  links "link:@hey:RULES.md->docs/->alone/rules.md->taken.md" "link:@hey:SECURITY.md->docs/" "append:@hey:RULES.md->notes/a.md->notes/b.md"
  hey link --preview
}

test_the_preview_counts_what_goes_into_one_folder() {
  outcome_of previewed
  assert_succeeded
  assert_contains "docs/ (2)" "$OUTPUT"
  assert_not_contains "docs/RULES.md" "$OUTPUT"
}

test_the_preview_names_what_is_alone_in_its_folder() {
  outcome_of previewed
  assert_contains "alone/rules.md" "$OUTPUT"
}

test_the_preview_names_each_file_it_edits() {
  outcome_of previewed
  assert_contains "notes/a.md" "$OUTPUT"
  assert_contains "notes/b.md" "$OUTPUT"
}

test_the_preview_leaves_out_what_will_not_change() {
  outcome_of previewed
  assert_not_contains "taken.md" "$OUTPUT"
}

test_a_verbose_preview_names_every_file() {
  local path
  continue_from previewed
  hey link --preview -v
  assert_succeeded
  for path in docs/RULES.md docs/SECURITY.md taken.md; do
    assert_contains "$path" "$OUTPUT"
  done
}

test_the_preview_names_each_file_it_replaces() {
  continue_from previewed
  hey link --preview --overwrite
  assert_contains "taken.md" "$OUTPUT"
  assert_same mine "$(cat "$PROJECT/taken.md")"
}

test_the_preview_names_the_harness_it_links_to() {
  project::new claude
  chosen claude
  hey link --preview
  assert_contains "$(jq -r .name "$DOTHEY/.core/harnesses/claude/harness.json")" "$OUTPUT"
}

# --- What an entry may link, all in one map

scenario::every_origin() {
  new_plugin acme/widgets
  placed_plugin acme/widgets widgets
  mkdir -p "$DOTHEY/Notes/deep.er" "$PROJECT/docs" "$DOTHEY/.core/modules/newmodule/skills/new-skill" \
    "$DOTHEY/.core/system/link/skills/not-a-skill" "$DOTHEY/.core/modules/notes/agents"
  : > "$DOTHEY/Notes/deep.er/n.md"
  : > "$DOTHEY/.core/modules/newmodule/skills/new-skill/SKILL.md"
  : > "$DOTHEY/.core/modules/notes/agents/notes-agent.md"
  : > "$DOTHEY/.core/modules/notes/agents/README.txt"
  links "link:@hey:RULES.md->one.md->two/rules.md->docs/" "link:@hey:Notes/deep.er/n.md->dotted/n.md" "link:@hey:Notes/*->notes/" \
    "link:@module:onboarding:skills->whole/skills" "link:@module:onboarding:skills/hey-core-tools->one/hey-core-tools" "link:@module:tasks:skills/*->each/" \
    "link:@module:link:commands/link.sh->system/link.sh" "link:@plugin:acme.widgets:plugin.json->plugin/widgets.json" \
    "link:@dotheySkills->dothey/" "link:@pluginsSkills->plugins/" "link:@dotheyAgents->agents/" \
    "append:@hey:RULES.md->a.md->b.md"
  link_all
}

test_an_origin_goes_to_each_of_its_destinations() {
  outcome_of every_origin
  assert_succeeded
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/one.md"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/two/rules.md"
  assert_holds "<!-- dothey (new file) -->" "$PROJECT/a.md"
  assert_holds "<!-- dothey (new file) -->" "$PROJECT/b.md"
}

test_a_destination_folder_takes_an_origin_under_its_name() {
  outcome_of every_origin
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/docs/RULES.md"
}

test_origins_name_files_in_dothey_its_modules_and_its_plugins() {
  outcome_of every_origin
  assert_links_to "$DOTHEY/Notes/deep.er/n.md" "$PROJECT/dotted/n.md"
  assert_links_to "$DOTHEY/.core/modules/onboarding/skills" "$PROJECT/whole/skills"
  assert_links_to "$DOTHEY/.core/modules/onboarding/skills/hey-core-tools" "$PROJECT/one/hey-core-tools"
  assert_links_to "$DOTHEY/.core/system/link/commands/link.sh" "$PROJECT/system/link.sh"
  assert_links_to "$DOTHEY/.plugins/acme/widgets/plugin.json" "$PROJECT/plugin/widgets.json"
}

test_a_star_links_each_thing_inside() {
  outcome_of every_origin
  assert_links_to "$DOTHEY/Notes/deep.er" "$PROJECT/notes/deep.er"
  assert_links_to "$DOTHEY/.core/modules/tasks/skills/hey-create-task" "$PROJECT/each/hey-create-task"
}

test_the_sets_hold_every_skill_and_agent_of_dotheys_or_the_plugins() {
  outcome_of every_origin
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/dothey/hey-core-onboarding"
  assert_links_to "$DOTHEY/.core/modules/newmodule/skills/new-skill" "$PROJECT/dothey/new-skill"
  assert_links_to "$DOTHEY/.core/modules/notes/agents/notes-agent.md" "$PROJECT/agents/notes-agent.md"
  assert_links_to "$DOTHEY/.plugins/acme/widgets/skills/widgets-example" "$PROJECT/plugins/widgets-example"
  assert_same widgets-example "$(ls "$PROJECT/plugins")"
  assert_absent "$PROJECT/dothey/widgets-example"
}

test_the_sets_leave_out_what_is_no_skill_or_agent() {
  outcome_of every_origin
  assert_absent "$PROJECT/dothey/not-a-skill"
  assert_absent "$PROJECT/agents/README.txt"
}

# --- What it refuses, all in one map, beside an entry that's fine

scenario::refused_entries() {
  new_plugin acme/widgets
  placed_plugin acme/widgets widgets
  printf 'HEY_GH_TOKEN=hidden\n' > "$SCRATCH/env"
  mkdir "$PROJECT/.git"
  cp "$SCRATCH/env" "$PROJECT/.env"
  links "link:@hey:RULES.md->fine.md" \
    "link:@hey:.->leak8" \
    "link:@hey:../.env->leak1" "link:@hey:../../.env->leak2" "link:@plugin:acme.widgets:../../../.env->leak3" "link:../x->leak4" "append:@hey:../.env->leak5" \
    "link:@everything->leak6" "link:SECURITY.md->leak7" \
    "link:@hey:SECURITY.md->.git/hooks/pre-commit->.env" "append:@hey:AGENTS.md->.git/config->@hey:Notes/x.md" \
    "append:@plugin:acme.widgets:plugin.json->@hey:x.conf->.env" "link:@plugin:acme.widgets:plugin.json->@hey:AGENTS.md"
  hey link -y
}

test_origins_stay_inside_dothey() {
  outcome_of refused_entries
  assert_status 1
  assert_empty "$(find "$PROJECT" -maxdepth 1 -name 'leak*')"
}

test_nothing_lands_in_git_or_the_env_or_dotheys_own_files() {
  outcome_of refused_entries
  assert_empty "$(find "$PROJECT/.git" -mindepth 1)"
  assert_same HEY_GH_TOKEN=hidden "$(cat "$PROJECT/.env")"
  assert_real "$DOTHEY/AGENTS.md"
  assert_absent "$DOTHEY/x.conf"
  assert_absent "$DOTHEY/Notes/x.md"
}

test_an_append_never_copies_what_is_outside_dothey() {
  printf 'hidden\n' > "$PROJECT/outside.md"
  ln -s ../../outside.md "$DOTHEY/Notes/outside.md"
  ln -s ../RULES.md "$DOTHEY/Notes/inside.md"
  links "append:@hey:Notes/outside.md->leak.md" "append:@hey:Notes/inside.md->fine.md"
  link_all
  assert_status 1
  assert_absent "$PROJECT/leak.md"
  assert_file_exists "$PROJECT/fine.md"
}

test_what_is_refused_is_named_and_the_rest_still_linked() {
  outcome_of refused_entries
  assert_contains @everything "$ERRORS"
  assert_contains .git/hooks/pre-commit "$ERRORS"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/fine.md"
}

test_a_map_out_of_shape_links_nothing_and_is_left_as_written() {
  local map
  while IFS= read -r map; do
    settings "\"links\": $map"
    cp "$DOTHEY/hey.json" "$SCRATCH/before"
    link_all
    assert_status 1 "$map"
    assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
    assert_empty "$(link_state | grep -v '^hey ')" "$map"
  done <<'CASES'
{"@hey:RULES.md": "rules.md", "link": {"@hey:AGENTS.md": ["AGENTS.md"]}}
{"@hey:RULES.md": ["rules.md"],}
["@hey:RULES.md"]
{"@hey:RULES.md": ["@env:MY_PATH"]}
CASES
}

test_a_key_defined_twice_is_reported_and_its_last_value_counts() {
  settings '"links": {"@hey:AGENTS.md": ["AGENTS.md"], "@hey:AGENTS.md": ["agents.md"], "acme/widgets": {"@hey:RULES.md": ["a.md"], "@hey:RULES.md": ["b.md"]}}'
  hey link -y
  assert_contains '"@hey:AGENTS.md"' "$ERRORS"
  assert_contains '"@hey:RULES.md"' "$ERRORS"
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/agents.md"
}

# --- Taking links back

# RULES.md and SECURITY.md linked into one folder, RULES.md alone beside it,
# and a section appended to a new file and to one there was.
scenario::some_links() {
  : > "$PROJECT/empty.md"
  links "link:@hey:RULES.md->docs/rules.md->rules.md" "link:@hey:SECURITY.md->docs/security.md" "append:@hey:STANDARDS.md->empty.md->made.md"
  link_all
}

test_an_entry_deleted_from_the_map_takes_only_its_own_back() {
  continue_from some_links
  rm "${PROJECT:?}/docs/security.md"
  edit_settings 'del(.links["@hey:RULES.md"]) | del(.links.append["@hey:STANDARDS.md"])'
  link_all
  assert_succeeded
  assert_absent "$PROJECT/docs/rules.md"
  assert_absent "$PROJECT/rules.md"
  # One removed by hand is made again, as its entry still asks for it
  assert_links_to "$DOTHEY/SECURITY.md" "$PROJECT/docs/security.md"
}

test_a_skip_wins_over_its_entry_and_spares_real_files() {
  continue_from some_links
  printf 'mine\n' > "$PROJECT/real.md"
  edit_settings '.links.skip = {"@hey:RULES.md": ["rules.md", "real.md", ".git/config"], "@hey:STANDARDS.md": ["empty.md", "made.md"]}'
  link_all
  assert_succeeded
  assert_absent "$PROJECT/rules.md"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/docs/rules.md"
  assert_same mine "$(cat "$PROJECT/real.md")"
  # A file it made goes with its section; one there was stays
  assert_absent "$PROJECT/made.md"
  assert_same "" "$(cat "$PROJECT/empty.md")"
  assert_file_exists "$PROJECT/empty.md"
}

test_a_skip_of_another_dothey_origin_takes_nothing_back() {
  continue_from some_links
  edit_settings '.links.skip = {"@hey:NOMENCLATURE.md": ["made.md", "empty.md"]}'
  cp "$PROJECT/made.md" "$SCRATCH/made"
  cp "$PROJECT/empty.md" "$SCRATCH/empty"
  link_all
  assert_succeeded
  assert_unchanged "$SCRATCH/made" "$PROJECT/made.md"
  assert_unchanged "$SCRATCH/empty" "$PROJECT/empty.md"
}

test_only_links_into_dothey_that_nothing_asks_for_are_pruned() {
  links "link:@dotheySkills->.claude/skills/"
  given link_all
  ln -s ../../.hey/RULES.md "$PROJECT/.claude/skills/stray"
  ln -s "../../.hey/.core/modules/onboarding/skills/removed" "$PROJECT/.claude/skills/removed"
  ln -s /nonexistent/elsewhere "$PROJECT/.claude/skills/foreign"
  printf 'mine\n' > "$PROJECT/mine.md"
  ln -s ../../mine.md "$PROJECT/.claude/skills/mine"
  own_skill .claude/skills/own
  link_all
  assert_succeeded
  assert_absent "$PROJECT/.claude/skills/stray"
  assert_absent "$PROJECT/.claude/skills/removed"
  assert_same /nonexistent/elsewhere "$(readlink "$PROJECT/.claude/skills/foreign")"
  assert_links_to "$PROJECT/mine.md" "$PROJECT/.claude/skills/mine"
  assert_file_exists "$PROJECT/.claude/skills/own/SKILL.md"
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/.claude/skills/hey-core-onboarding"
}

# --- Modules turned off

test_nothing_of_a_module_turned_off_is_linked() {
  mkdir -p "$DOTHEY/.core/modules/release/skills/hey-release-example"
  printf -- '---\nname: hey-release-example\ndescription: An example.\n---\n' > "$DOTHEY/.core/modules/release/skills/hey-release-example/SKILL.md"
  settings '"featureFlags": {"release": true}, "links": {"@dotheySkills": ["skills/"]}'
  link_all
  assert_succeeded
  assert_links_to "$DOTHEY/.core/modules/release/skills/hey-release-example" "$PROJECT/skills/hey-release-example"
  settings '"featureFlags": {}, "links": {"@dotheySkills": ["skills/"], "@module:release:skills/hey-release-example": ["one"]}'
  link_all
  assert_status 1
  assert_absent "$PROJECT/skills/hey-release-example"
  assert_absent "$PROJECT/one"
  assert_links_to "$DOTHEY/$ONBOARDING" "$PROJECT/skills/hey-core-onboarding"
}
