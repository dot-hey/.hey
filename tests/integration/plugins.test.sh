# shellcheck shell=bash
# Plugins as installed: their files, commands, settings, and what they can't
# reach.

set_up() {
  continue_from plugin_added
}

# --- Installing

test_only_the_dothey_folder_is_installed_and_nothing_lands_elsewhere() {
  project::new
  new_plugin acme/widgets
  printf 'repository readme\n' > "$PROJECT/widgets/README.md"
  (cd "$PROJECT" && find . | LC_ALL=C sort) > "$SCRATCH/before"
  add_plugin acme/widgets widgets
  assert_same "$(cd "$PROJECT/widgets/dothey" && find . -type f | LC_ALL=C sort)" "$(cd "$DOTHEY/.plugins/acme/widgets" && find . -type f | LC_ALL=C sort)"
  assert_empty "$( (cd "$PROJECT" && find . | LC_ALL=C sort) | comm -13 "$SCRATCH/before" - | grep -v '^\./\.hey/\.plugins')"
}

test_a_plugin_is_added_by_a_person_only() {
  project::new
  new_plugin acme/widgets
  hey plugins:add acme/widgets --from widgets --yes
  assert_status 5
  hey plugins:add acme/widgets --from widgets --preview
  assert_succeeded
  assert_absent "$DOTHEY/.plugins/acme"
  hey plugins:list --json
  assert_same '[]' "$OUTPUT"
}

test_installed_plugins_are_listed() {
  hey plugins:list
  assert_contains "acme/widgets  path:widgets" "$OUTPUT"
  hey plugins:list --json
  assert_same '["acme/widgets"]' "$(json 'map(.name)' "$OUTPUT")"
}

test_a_new_plugin_stays_inside_the_project() {
  hey plugins:new acme/outside ../outside
  assert_status 1
  assert_absent "$SCRATCH/outside"
  hey plugins:new acme/inside --into packages/inside
  assert_succeeded
  assert_file_exists "$PROJECT/packages/inside/dothey/plugin.json"
}

test_a_repository_installs_as_committed() {
  local commit
  project::new
  new_plugin acme/widgets
  commit=$(commit_all "$PROJECT/widgets")
  printf 'not committed\n' > "$PROJECT/widgets/dothey/context/DRAFT.md"
  add_plugin acme/widgets widgets
  assert_same "{\"id\":\"acme/widgets\",\"origin\":\"path:widgets\",\"ref\":\"main\",\"commit\":\"$commit\",\"directory\":\"widgets\"}" \
    "$(json_in '.plugins[]' "$DOTHEY/.plugins/plugins-lock.json")"
  assert_absent "$DOTHEY/.plugins/acme/widgets/context/DRAFT.md"
}

# Fetches acme/widgets from <directory> at <ref>.
fetch() {
  core 'hey::use core.system.plugins.service; core.system.plugins.service::fetch acme/widgets "$1" "$2"' "$@"
}

test_a_ref_the_source_does_not_have_is_refused() {
  fetch main widgets
  assert_status 1 "a folder has no refs"
  commit_all "$PROJECT/widgets" > /dev/null
  fetch main widgets
  assert_succeeded
  fetch nope widgets
  assert_status 1
}

test_an_update_says_what_changed() {
  echo '# changed' >> "$PROJECT/widgets/dothey/commands/hello.sh"
  : > "$PROJECT/widgets/dothey/added.sh"
  rm "$PROJECT/widgets/dothey/context/STANDARDS.md"
  core 'hey::use core.system.plugins.service
    core.system.plugins.service::fetch acme/widgets "" widgets
    core.system.plugins.service::changed_files acme/widgets "$PLUGIN_SOURCE"'
  assert_same $'added\tadded.sh\nchanged\tcommands/hello.sh\nremoved\tcontext/STANDARDS.md' "$(LC_ALL=C sort <<< "$OUTPUT")"
}

test_leftover_variables_point_nothing_elsewhere() {
  mkdir "$PROJECT/precious"
  : > "$PROJECT/precious/keep"
  PLUGINS_WORKSPACE="$PROJECT/precious" HEY_PLUGIN=other/gizmos fetch "" widgets
  assert_succeeded
  assert_file_exists "$PROJECT/precious/keep"
}

# --- Names

test_names_that_differ_in_a_sign_are_different_plugins() {
  local plugin
  project::new
  for plugin in acme/my-plg acme/my.plg acme/my_plg; do
    bare_plugin "src/$plugin" "{\"description\": \"$plugin\", \"settings\": {\"mode\": \"x\"}}"
    add_plugin "$plugin" "src/$plugin"
  done
  assert_same '["acme/my-plg","acme/my.plg","acme/my_plg"]' "$(json_in '.plugins | map(.id)' "$DOTHEY/.plugins/plugins-lock.json")"
  assert_same "acme/my-plg acme/my.plg acme/my_plg" "$(cat "$DOTHEY"/.plugins/acme/*/plugin.json | jq -r .description | joined --sorted)"
  assert_same "acme/my-plg acme/my.plg acme/my_plg" "$(setting '.plugins | keys[]' | joined --sorted)"
}

test_removing_one_leaves_the_plugin_named_alike() {
  project::new
  bare_plugin y '{"description": "d"}'
  bare_plugin xy '{"description": "d"}'
  add_plugin acme-x/y y
  add_plugin acme/x-y xy
  remove_plugin acme/x-y
  assert_same '["acme-x/y"]' "$(json_in '.plugins | map(.id)' "$DOTHEY/.plugins/plugins-lock.json")"
  assert_file_exists "$DOTHEY/.plugins/acme-x/y/plugin.json"
}

test_a_plugin_in_a_folder_of_another_name_works_by_its_own() {
  local folder
  project::new
  bare_plugin src '{"description": "d", "settings": {"mode": "fast"}}'
  mkdir -p "$PROJECT/src/dothey/skills/plg-skill"
  printf -- '---\nname: plg-skill\ndescription: d\n---\n' > "$PROJECT/src/dothey/skills/plg-skill/SKILL.md"
  add_plugin acme/my.plg src
  folder=$(json_in '.plugins[] | select(.id == "acme/my.plg") | .directory' "$DOTHEY/.plugins/plugins-lock.json")
  assert_not_same my.plg "$folder"
  probe_command "acme/$folder" 'hey::plugin_setting mode'
  hey acme:probe
  assert_same fast "$OUTPUT"
  take_links acme/my.plg
  assert_links_to "$DOTHEY/.plugins/acme/$folder/skills/plg-skill" "$PROJECT/.agents/skills/plg-skill"
  remove_plugin acme/my.plg
  assert_absent "$DOTHEY/.plugins/acme/$folder"
}

# --- Commands

test_a_command_runs_under_its_owner() {
  hey acme:hello dotHey
  assert_succeeded
  assert_contains "Hello, dotHey!" "$OUTPUT"
}

test_a_command_another_plugin_has_is_refused() {
  new_plugin acme/gadgets
  validate_plugin acme/gadgets gadgets
  assert_status 1
  assert_contains acme:hello "$ERRORS"
}

test_an_owner_the_user_names_runs_without_its_prefix() {
  settings '"plugins": {"unprefixedCommandOwners": "@env:OWNERS"}'
  printf 'OWNERS=["other", "acme", "Not_Valid"]\n' > "$PROJECT/.env"
  hey --json
  assert_contains $'\nhello\n' $'\n'"$(json '.commands[].name' "$OUTPUT")"$'\n'
  assert_not_contains acme:hello "$OUTPUT"
  hey hello dotHey
  assert_contains "Hello, dotHey!" "$OUTPUT"
  hey acme:hello dotHey
  assert_succeeded
  printf 'OWNERS=\n' > "$PROJECT/.env"
  hey hello dotHey
  assert_status 2
}

test_a_command_that_clashes_keeps_its_prefix() {
  mkdir "$DOTHEY/.plugins/acme/widgets/commands/plugins"
  printf 'DESCRIPTION="Probe."\nusage() { :; }\nhandle() { echo hijacked; }\n' > "$DOTHEY/.plugins/acme/widgets/commands/plugins/list.sh"
  new_plugin other/gadgets
  add_plugin other/gadgets gadgets
  settings '"plugins": {"unprefixedCommandOwners": ["acme", "other"]}'
  hey plugins:list
  assert_not_contains hijacked "$OUTPUT"
  hey acme:plugins:list
  assert_contains hijacked "$OUTPUT"
  hey other:hello you
  assert_contains "Hello, you!" "$OUTPUT"
  hey --json
  assert_same "acme:plugins:list hello other:hello" "$(json '.commands[].name' "$OUTPUT" | grep -E '^(acme|other|hello)' | joined --sorted)"
}

# --- Settings and secrets

test_settings_are_written_on_install_and_read_from_there_only() {
  project::new
  settings '"plugins": {"acme/widgets": {"mode": "mine"}}, "tasks": {"service": "github"}'
  bare_plugin widgets '{"description": "d", "settings": {"mode": "fast", "apiUrl": "https://a.test", "strict": false}}'
  add_plugin acme/widgets widgets
  assert_same '{"mode":"mine","apiUrl":"https://a.test","strict":false}' "$(setting '.plugins["acme/widgets"]')"
  probe_command acme/widgets '"$@"'
  hey acme:probe hey::plugin_setting mode
  assert_same mine "$OUTPUT"
  hey acme:probe hey::plugin_setting strict
  assert_same false "$OUTPUT"
  hey acme:probe hey::setting tasks.service
  assert_same github "$OUTPUT"
  settings '"plugins": {"acme/widgets": {"apiUrl": "@env:WIDGETS_URL"}}'
  printf 'WIDGETS_URL=https://env.test\n' > "$PROJECT/.env"
  hey acme:probe hey::plugin_setting apiUrl
  assert_same https://env.test "$OUTPUT"
  hey acme:probe hey::plugin_setting mode
  assert_status 1 "plugin.json is never read for a setting"
}

test_only_a_plugins_code_reads_its_settings_and_only_dothey_saves_its_own() {
  probe_command acme/widgets '"$@"'
  cp "$DOTHEY/hey.json" "$SCRATCH/before"
  hey acme:probe hey::save_setting tasks.service '"github"'
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$DOTHEY/hey.json"
  core 'hey::plugin_setting mode'
  assert_status 1
}

test_its_settings_go_with_the_plugin() {
  project::new
  bare_plugin widgets '{"description": "d", "settings": {"mode": "fast"}}'
  add_plugin acme/widgets widgets
  assert_same fast "$(setting '.plugins["acme/widgets"].mode')"
  remove_plugin acme/widgets
  assert_empty "$(setting '.plugins["acme/widgets"]')"
}

test_a_plugin_reads_only_the_secrets_that_carry_its_prefix() {
  printf 'HEY_GH_TOKEN=hidden\nHEY_ACME_WIDGETS__KEY=own\n' > "$PROJECT/.env"
  probe_command acme/widgets 'hey::secret "$1"'
  hey acme:probe HEY_ACME_WIDGETS__KEY
  assert_same own "$OUTPUT"
  hey acme:probe HEY_GH_TOKEN
  assert_status 2
  assert_not_contains hidden "$OUTPUT$ERRORS"
}

# --- What a plugin can't do

test_a_plugin_gets_no_path_but_its_own() {
  local kind
  probe_command acme/widgets 'hey::path "$1"'
  hey acme:probe plugin
  assert_same "$DOTHEY/.plugins/acme/widgets" "$OUTPUT"
  for kind in data env; do
    hey acme:probe "$kind"
    assert_status 1 "$kind"
    assert_empty "$OUTPUT"
  done
}

test_a_plugin_loads_the_framework_but_no_internals_nor_other_plugins() {
  local module
  mkdir -p "$DOTHEY/.plugins/other/gizmos"
  : > "$DOTHEY/.plugins/other/gizmos/tool.sh"
  probe_command acme/widgets 'hey::use "$@"; echo loaded'
  hey acme:probe framework.helpers.text framework.console.output framework.integrations.github.service
  assert_same loaded "$OUTPUT"
  for module in core.modules.notes.service framework.integrations.github.internal.route plugins.other.gizmos.tool; do
    hey acme:probe "$module"
    assert_status 1 "$module"
    assert_contains "may not use $module" "$ERRORS"
  done
}

test_a_plugin_cannot_disarm_a_guard_or_pass_for_another() {
  local code
  for code in 'guards::link_destination() { return 0; }' 'HEY_PLUGIN=""'; do
    probe_command acme/widgets "$code; echo went on"
    hey acme:probe
    assert_status 1 "$code"
    assert_contains readonly "$ERRORS"
    assert_not_contains "went on" "$OUTPUT"
  done
}
