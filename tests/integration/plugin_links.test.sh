# shellcheck shell=bash
# What plugins suggest linking, and what their users make of it.

# @tags f002

WIDGETS_ORIGIN="@plugin:acme.widgets:plugin.json"
SKILL="skills/widgets-example"

set_up() {
  project::new
}

# acme/widgets, suggesting a link and an append, and taken.
scenario::links_taken() {
  new_plugin acme/widgets
  printf -- '---\ndescription: Widget rules.\n---\n\nwidgets rule\n' > "$PROJECT/widgets/dothey/context/STANDARDS.md"
  cp "$PROJECT/widgets/dothey/context/STANDARDS.md" "$PROJECT/widgets/dothey/context/WIDGETS.md"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
}

# --- What's suggested

test_what_a_plugin_holds_waits_in_the_map() {
  new_plugin acme/widgets
  mkdir -p "$PROJECT/widgets/dothey/agents" "$PROJECT/widgets/dothey/stubs"
  : > "$PROJECT/widgets/dothey/agents/widgets-helper.md"
  printf 'x\n' > "$PROJECT/widgets/dothey/stubs/widgets.conf.stub"
  manifest widgets "link:@dotheySkills->.h/skills" "link:agents/*->.h/agents" "append:context/STANDARDS.md->@hey:NOMENCLATURE.md->notes.md"
  add_plugin acme/widgets widgets
  assert_same '{"@dotheySkills":[".h/skills"],"@plugin:acme.widgets:agents/*":[".h/agents"],"@plugin:acme.widgets:skills/*":[".agents/skills/"],"append":{"@plugin:acme.widgets:context/STANDARDS.md":["@hey:NOMENCLATURE.md","notes.md"],"@plugin:acme.widgets:stubs/widgets.conf.stub":["widgets.conf"]}}' \
    "$(setting '.links.inactive["acme/widgets"]')"
  hey link -y
  assert_succeeded
  assert_absent "$PROJECT/.h"
  assert_absent "$PROJECT/widgets.conf"
}

test_the_map_is_edited_in_place_as_plugins_come_and_go() {
  printf '{\n  "state": {"migrations": %s},\n  "links": {\n  "@hey:AGENTS.md": ["AGENTS.md"],    "@hey:RULES.md": ["rules.md"],\n  "append": {},\n  "skip": {},\n  "inactive": {}\n  }\n}\n' "$(shipped_migrations)" > "$DOTHEY/hey.json"
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
  assert_same '[".agents/skills/"]' "$(setting '.links.inactive["acme/widgets"]["@plugin:acme.widgets:skills/*"]')"
  assert_same "$(sed '/"inactive"/,$d' "$SCRATCH/before")" "$(sed '/"inactive"/,$d' "$DOTHEY/hey.json")"
  remove_plugin acme/widgets
  hey link -y
  assert_succeeded
  assert_same "$(sed '/"inactive"/,$d' "$SCRATCH/before")" "$(sed '/"inactive"/,$d' "$DOTHEY/hey.json")"
  assert_same '{}' "$(setting .links.inactive)"
}

# --- Taking them, and giving them back

test_taken_links_are_made_and_their_context_appended() {
  outcome_of links_taken
  assert_succeeded
  assert_links_to "$DOTHEY/.plugins/acme/widgets/$SKILL" "$PROJECT/.agents/$SKILL"
  assert_same '{}' "$(setting .links.inactive)"
  assert_holds "
<!-- acme/widgets -->
---
## acme/widgets
> description: Widget rules.

widgets rule
<!-- /acme/widgets -->" "$DOTHEY/STANDARDS.md"
  assert_same "---
name: WIDGETS.md
description: Widget rules.
---

<!-- acme/widgets (new file) -->
---
## acme/widgets
> description: Widget rules.

widgets rule
<!-- /acme/widgets -->" "$(cat "$DOTHEY/WIDGETS.md")"
}

test_linking_again_appends_nothing_twice() {
  continue_from links_taken
  cp "$DOTHEY/STANDARDS.md" "$SCRATCH/standards"
  cp "$DOTHEY/WIDGETS.md" "$SCRATCH/widgets"
  hey link -y
  assert_succeeded
  assert_unchanged "$SCRATCH/standards" "$DOTHEY/STANDARDS.md"
  assert_unchanged "$SCRATCH/widgets" "$DOTHEY/WIDGETS.md"
}

test_unlinking_takes_everything_back_to_wait_again() {
  continue_from links_taken
  hey plugins:link acme/widgets -y
  assert_status 5 "nothing is waiting"
  hey plugins:unlink acme/widgets -y
  assert_succeeded
  assert_absent "$PROJECT/.agents/$SKILL"
  assert_absent "$DOTHEY/WIDGETS.md"
  assert_unchanged "$SOURCE_DIR/STANDARDS.md" "$DOTHEY/STANDARDS.md"
  assert_same '[".agents/skills/"]' "$(setting '.links.inactive["acme/widgets"]["@plugin:acme.widgets:skills/*"]')"
  assert_empty "$(setting '.links["acme/widgets"]')"
  hey plugins:unlink acme/widgets -y
  assert_status 5 "nothing is active"
}

test_removing_a_plugin_takes_its_links_and_keeps_the_projects_records() {
  continue_from links_taken
  mkdir "$DOTHEY/Widgets"
  printf 'kept\n' > "$DOTHEY/Widgets/w001.md"
  hey plugins:remove acme/widgets
  assert_status 5 "a person removes a plugin"
  assert_file_exists "$DOTHEY/.plugins/acme/widgets/plugin.json"
  remove_plugin acme/widgets
  hey link --remove-uninstalled -y
  assert_succeeded
  assert_absent "$DOTHEY/.plugins/acme"
  assert_absent "$PROJECT/.agents/$SKILL"
  assert_unchanged "$SOURCE_DIR/STANDARDS.md" "$DOTHEY/STANDARDS.md"
  assert_lacks acme "$DOTHEY/hey.json"
  assert_same kept "$(cat "$DOTHEY/Widgets/w001.md")"
}

test_removing_a_plugin_never_linked_sweeps_nothing() {
  continue_from plugin_added
  printf 'mine\n<!-- acme/widgets -->\nkept\n<!-- /acme/widgets -->\n' > "$DOTHEY/STANDARDS.md"
  settings
  remove_plugin acme/widgets
  hey link --remove-uninstalled -y
  assert_succeeded
  assert_empty "$OUTPUT"
  assert_holds kept "$DOTHEY/STANDARDS.md"
  assert_empty "$(setting .links)"
}

test_a_preview_takes_nothing() {
  continue_from plugin_added
  hey plugins:link acme/widgets --preview
  assert_succeeded
  assert_absent "$PROJECT/.agents/$SKILL"
  assert_empty "$(setting '.links["acme/widgets"]')"
}

test_fresh_suggestions_leave_the_taken_ones_linked() {
  continue_from links_taken
  hey link -y --refresh-plugin acme/widgets
  assert_succeeded
  assert_same '[".agents/skills/"]' "$(setting '.links.inactive["acme/widgets"]["@plugin:acme.widgets:skills/*"]')"
  assert_links_to "$DOTHEY/.plugins/acme/widgets/$SKILL" "$PROJECT/.agents/$SKILL"
}

# --- When they meet the user's, dotHey's, or another plugin's

test_the_users_own_entries_win_over_a_plugins() {
  links "link:@hey:RULES.md->rules.md" "append:@hey:STANDARDS.md->notes.md" "skip:$WIDGETS_ORIGIN->skipped.json"
  new_plugin acme/widgets
  manifest widgets "link:plugin.json->widgets.json->rules.md->skipped.json" "append:plugin.json->notes.md"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
  hey link -y
  assert_succeeded
  assert_links_to "$DOTHEY/.plugins/acme/widgets/plugin.json" "$PROJECT/widgets.json"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/rules.md"
  assert_absent "$PROJECT/skipped.json"
  assert_holds "<!-- dothey" "$PROJECT/notes.md"
  assert_holds "<!-- acme/widgets -->" "$PROJECT/notes.md"
  assert_same '["@hey:RULES.md","append","skip","acme/widgets","inactive"]' "$(setting '.links | keys_unsorted')"
}

test_a_plugin_never_replaces_what_dothey_links() {
  continue_from plugin_added
  mkdir -p "$DOTHEY/.plugins/acme/widgets/skills/hey-onboarding"
  : > "$DOTHEY/.plugins/acme/widgets/skills/hey-onboarding/SKILL.md"
  links "link:@hey:AGENTS.md->AGENTS.md" "link:@dotheySkills->.claude/skills/" "link:@hey:RULES.md->rules/RULES.md" \
    "link:@pluginsSkills->.claude/skills" "link:$WIDGETS_ORIGIN->AGENTS.md" "link:@hey:SECURITY.md->rules/RULES.md"
  hey link -y
  assert_succeeded
  assert_links_to "$DOTHEY/AGENTS.md" "$PROJECT/AGENTS.md"
  assert_links_to "$DOTHEY/.core/modules/onboarding/skills/hey-onboarding" "$PROJECT/.claude/skills/hey-onboarding"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/rules/RULES.md"
}

test_the_first_plugin_keeps_what_another_one_wants_too() {
  continue_from plugin_added
  new_plugin other/widgets other
  rm "$PROJECT/other/dothey/commands/hello.sh"
  validate_plugin other/widgets other
  assert_succeeded "a clash is only reported"
  assert_contains "$SKILL" "$ERRORS"
  add_plugin other/widgets other
  take_links acme/widgets
  take_links other/widgets
  hey link -y
  assert_succeeded
  assert_links_to "$DOTHEY/.plugins/acme/widgets/$SKILL" "$PROJECT/.agents/$SKILL"
}

test_the_first_plugin_keeps_its_link_as_another_ones_are_taken() {
  project::new
  bare_plugin first '{"description": "d", "link": {"plugin.json": ["shared.json"]}}'
  bare_plugin second '{"description": "d", "link": {"plugin.json": ["shared.json", "rules.md", "own.json"]}}'
  links "link:@hey:RULES.md->rules.md"
  add_plugin acme/first first
  add_plugin acme/second second
  take_links acme/first
  given hey link -y
  hey plugins:link acme/second -y
  assert_succeeded
  assert_links_to "$DOTHEY/.plugins/acme/first/plugin.json" "$PROJECT/shared.json"
  assert_links_to "$DOTHEY/RULES.md" "$PROJECT/rules.md"
  assert_links_to "$DOTHEY/.plugins/acme/second/plugin.json" "$PROJECT/own.json"
}

test_a_clash_is_reported_before_adding_but_never_with_itself() {
  new_plugin acme/widgets
  mkdir -p "$PROJECT/widgets/dothey/skills/hey-onboarding" "$PROJECT/widgets/dothey/skills/review"
  : > "$PROJECT/widgets/dothey/skills/review/SKILL.md"
  manifest widgets "link:plugin.json->widgets.conf"
  validate_plugin acme/widgets widgets
  assert_succeeded
  assert_contains skills/hey-onboarding "$ERRORS"
  assert_not_contains skills/review "$ERRORS"
  add_plugin acme/widgets widgets
  validate_plugin acme/widgets widgets
  assert_succeeded
  assert_not_contains widgets.conf "$ERRORS"
  bare_plugin gadgets '{"description": "d", "link": {"plugin.json": ["widgets.conf"]}}'
  validate_plugin other/gadgets gadgets
  assert_succeeded
  assert_contains widgets.conf "$ERRORS"
}

test_one_region_per_plugin_and_destination() {
  continue_from plugin_added
  links "append:$WIDGETS_ORIGIN->notes.conf" "append:@plugin:acme.widgets:commands/hello.sh->notes.conf"
  hey link -y
  assert_status 1
  assert_contains notes.conf "$ERRORS"
}

# --- What the user protects

test_protected_places_take_nothing_from_a_plugin_until_the_user_says_so() {
  bare_plugin widgets '{"description": "d", "append": {"plugin.json": ["@hey:AGENTS.md"]}}'
  validate_plugin acme/widgets widgets
  assert_succeeded "it's only reported"
  assert_contains .hey/AGENTS.md "$ERRORS"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
  assert_unchanged "$SOURCE_DIR/AGENTS.md" "$DOTHEY/AGENTS.md"
  edit_settings '.plugins.denyLinkDestination = []'
  hey link -y
  assert_succeeded
  assert_holds "<!-- acme/widgets -->" "$DOTHEY/AGENTS.md"
  edit_settings '.plugins.denyLinkOrigin = ["@plugin:acme.widgets:*"]'
  hey link -y
  assert_contains denyLinkOrigin "$ERRORS"
}

# --- Stubs

test_stubs_are_appended_and_never_overwrite() {
  bare_plugin widgets '{"description": "d"}'
  mkdir -p "$PROJECT/widgets/dothey/stubs/conf"
  echo theirs | tee "$PROJECT/widgets/dothey/stubs/widgets.conf.stub" "$PROJECT/widgets/dothey/stubs/conf/fresh.conf.stub" > /dev/null
  echo '{"theirs": true}' | tee "$PROJECT/widgets/dothey/stubs/settings.json.stub" "$PROJECT/widgets/dothey/stubs/mine.json.stub" > /dev/null
  printf 'mine\n' > "$PROJECT/widgets.conf"
  printf '{"mine": true}\n' > "$PROJECT/mine.json"
  add_plugin acme/widgets widgets
  hey plugins:link acme/widgets -y
  assert_same $'mine\n\n# acme/widgets\ntheirs\n# /acme/widgets' "$(cat "$PROJECT/widgets.conf")"
  assert_same $'# acme/widgets (new file)\ntheirs\n# /acme/widgets' "$(cat "$PROJECT/conf/fresh.conf")"
  assert_same '{"theirs": true}' "$(cat "$PROJECT/settings.json")"
  assert_same '{"mine": true}' "$(cat "$PROJECT/mine.json")"
  edit_settings '.links.skip = {"@plugin:acme.widgets:stubs": ["widgets.conf", "conf/fresh.conf", "settings.json"]}'
  hey link -y
  assert_succeeded
  assert_same mine "$(cat "$PROJECT/widgets.conf")"
  assert_absent "$PROJECT/conf/fresh.conf"
  assert_same '{"theirs": true}' "$(cat "$PROJECT/settings.json")"
}
