# shellcheck shell=bash
# The commands agents and dotHey's own interface run: never listed, so nobody
# else has to know them (cli.test.sh checks the listing).

# @tags f004 f006 f007

set_up() {
  project::new
}

# --- context:show, codes:explain

test_context_show_prints_a_section_as_it_reads() {
  hey context:show reporting
  assert_succeeded
  assert_contains "## Reporting" "$OUTPUT"
  assert_not_contains "## Voice" "$OUTPUT"
  assert_not_contains "<!-- session -->" "$OUTPUT"
}

# The topic name context:show gives the first section of DOTHEY.md.
first_topic() {
  grep -m1 '^## ' "$DOTHEY/.core/DOTHEY.md" | cut -c4- | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9][^a-z0-9]*/-/g; s/^-//; s/-$//'
}

test_context_show_lists_its_topics_and_refuses_others() {
  hey context:show
  assert_contains "$(first_topic)" "$OUTPUT"
  hey context:show nope
  assert_status 4
}

test_codes_explain_reads_the_codes_table() {
  hey codes:explain HEY-SETUP --json
  assert_same HEY-SETUP "$(json .code "$OUTPUT")"
  assert_contains hey-core-setup "$(json .next "$OUTPUT")"
  hey codes:explain HEY-NOPE
  assert_status 4
}

# --- status:show

# @tag f008
test_the_status_gives_the_projects_test_commands_as_a_list_whatever_they_are() {
  project::new
  hey status:show --json
  assert_same '[]' "$(json .tests.commands "$OUTPUT")"
  settings '"tests": {"commands": ["./check.sh"]}'
  hey status:show --json
  assert_same '["./check.sh"]' "$(json .tests.commands "$OUTPUT")"
  settings '"tests": {"commands": "./check.sh"}'
  hey status:show --json
  assert_same '[]' "$(json .tests.commands "$OUTPUT")"
}

# The feature record <name>, with <plan> and <map> as its sections.
feature_record() {
  {
    printf -- '---\nname: x\ndescription: x\n---\n\n## Description\n\nx\n\n## File Map\n\n%s\n' "${3:-None}"
    [ -z "$2" ] || printf '\n## Implementation Plan\n\n%s\n' "$2"
  } > "$DOTHEY/Features/$1.md"
}

test_the_status_comes_with_its_meaning() {
  local explained
  hey codes:explain HEY-SETUP --json
  explained=$(json '"HEY-SETUP: " + .meaning + " " + .next' "$OUTPUT")
  hey status:show --json
  assert_same HEY-SETUP "$(json .status "$OUTPUT")"
  assert_same "$explained" "$(json .message "$OUTPUT")"
}

# What is left to do, coded (moved here from the session context, f012).
test_a_ready_project_is_coded_ready() {
  ready_settings
  hey status:show --json
  assert_same READY "$(json .status "$OUTPUT")"
}

test_setup_still_due_is_coded() {
  ready_settings
  edit_settings '.state.setup.pending = ["context", "verify"]'
  hey status:show --json
  assert_same HEY-SETUP "$(json .status "$OUTPUT")"
}

test_no_setup_recorded_is_coded_as_setup_due() {
  ready_settings
  edit_settings 'del(.state.setup)'
  hey status:show --json
  assert_same HEY-SETUP "$(json .status "$OUTPUT")"
}

test_the_context_still_due_is_coded() {
  ready_settings
  edit_settings '.state.isReady = false | .state.setup.pending = ["context"]'
  hey status:show --json
  assert_same HEY-CONTEXT "$(json .status "$OUTPUT")"
}

# The status asks for the migration first, as every command but migrate does
test_a_pending_migration_comes_before_the_status() {
  ready_settings
  pending_migration 9999-sample :
  hey status:show --json
  assert_status 5
  hey migrate -y
  assert_succeeded
  hey status:show --json
  assert_same READY "$(json .status "$OUTPUT")"
}

# @tag f011
test_a_ready_project_without_its_name_is_told_to_write_it() {
  ready_settings
  edit_settings 'del(.project.name)'
  hey status:show --json
  assert_same HEY-PROJECT "$(json .status "$OUTPUT")"
}

# @tag f011
test_a_name_of_spaces_only_counts_as_missing() {
  ready_settings
  edit_settings '.project = {name: "   ", description: "A shop."}'
  hey status:show --json
  assert_same HEY-PROJECT "$(json .status "$OUTPUT")"
}

# @tag f011
test_a_description_that_is_no_text_counts_as_missing() {
  ready_settings
  edit_settings '.project = {name: "Acme", description: 42}'
  hey status:show --json
  assert_same HEY-PROJECT "$(json .status "$OUTPUT")"
}

# @tag f011
test_the_context_still_due_comes_before_the_project() {
  ready_settings
  edit_settings '.state.isReady = false | del(.project)'
  hey status:show --json
  assert_same HEY-CONTEXT "$(json .status "$OUTPUT")"
}

test_the_feature_changed_last_is_shown_with_its_stage() {
  hey status:show --json
  assert_same '{"feature":null}' "$(json '{feature}' "$OUTPUT")"
  printf 'x\n' > "$DOTHEY/Features/notes.md"
  feature_record f001--documented "" ""
  touch -t 202601010001 "$DOTHEY/Features/f001--documented.md"
  hey status:show --json
  assert_same '{"id":"f001","name":"documented","stage":"documented"}' "$(json .feature "$OUTPUT")"
  feature_record f002--built "" "- **Owns:** src/"
  touch -t 202601010002 "$DOTHEY/Features/f002--built.md"
  hey status:show --json
  assert_same '{"id":"f002","name":"built","stage":"built"}' "$(json .feature "$OUTPUT")"
  feature_record f003--planned "1. Do it." ""
  touch -t 202601010003 "$DOTHEY/Features/f003--planned.md"
  hey status:show --json
  assert_same '{"id":"f003","name":"planned","stage":"planned"}' "$(json .feature "$OUTPUT")"
}

test_a_record_name_is_escaped() {
  feature_record 'f001--a"b' "" ""
  hey status:show --json
  assert_same 'a"b' "$(json .feature.name "$OUTPUT")"
}

# @tag f006
test_the_status_gives_the_version_installed_or_null() {
  local version=9.8.7
  hey status:show --json
  assert_same null "$(printf '%s' "$OUTPUT" | jq -c .version)"
  edit_settings ".state.version = \"$version\""
  hey status:show --json
  assert_same "$version" "$(json .version "$OUTPUT")"
}

# @tag f006
test_the_status_gives_where_setup_stands_and_the_next_step() {
  local setup='{"harnesses":["claude"],"pending":["context"]}'
  hey codes:explain HEY-SETUP --json
  local next
  next=$(json .next "$OUTPUT")
  hey status:show --json
  assert_same '{"harnesses":[],"pending":[]}' "$(json .setup "$OUTPUT")"
  assert_same "$next" "$(json .next "$OUTPUT")"
  edit_settings ".state.setup = $setup"
  hey status:show --json
  assert_same "$setup" "$(json .setup "$OUTPUT")"
  assert_same HEY-CONTEXT "$(json .status "$OUTPUT")"
}

# @tag f011
test_the_status_asks_for_the_project_once_the_context_is_ready() {
  local next
  hey codes:explain HEY-PROJECT --json
  assert_succeeded
  next=$(json .next "$OUTPUT")
  edit_settings '.state.setup = {harnesses: ["claude"], pending: []} | .state.isReady = true'
  hey codes:explain HEY-PROJECT --json
  local meaning
  meaning=$(json .meaning "$OUTPUT")
  hey status:show --json
  assert_same HEY-PROJECT "$(json .status "$OUTPUT")"
  assert_same "$next" "$(json .next "$OUTPUT")"
  assert_same "$meaning" "$(json .meaning "$OUTPUT")"
  edit_settings '.project = {name: "Acme", description: "A shop for things."}'
  hey status:show --json
  assert_same READY "$(json .status "$OUTPUT")"
}

# --- context:list (f011)

# A record <dir>/<name>.md with the frontmatter <status>, as its newest when
# written last.
record() {
  mkdir -p "$DOTHEY/$1"
  printf -- '---\nname: x\ndescription: x\n%s---\n\nx\n' "${3:+status: $3$'\n'}" > "$DOTHEY/$1/$2.md"
}

# A context file <name> at the top of dotHey's folder, with <frontmatter>.
context_file() {
  printf -- '---\nname: x\ndescription: x\n%s---\n\nx\n' "${2:+$2$'\n'}" > "$DOTHEY/$1"
}

# The links map with dotHey's harness file appended to <destination>, and
# dotHey's skills and agents linked.
harness_links() {
  settings "\"tasks\": {\"service\": \"file\"}, \"links\": {\"@hey:AGENTS.md\": [\"AGENTS.md\"], \"@dotheySkills\": [\".claude/skills/\"], \"@dotheyAgents\": [\".claude/agents\"], \"append\": {\"@harness:claude:imports/CLAUDE.md\": [\"$1\"]}}"
}

# The paths in <list> of the listing, one per line.
listed() {
  json "[.$1[].path] | .[]" "$OUTPUT"
}

# @tag f011
test_instructions_are_agents_the_harness_files_the_preferences_and_the_rules_in_that_order() {
  local rules
  harness_links CLAUDE.md
  printf 'x\n' > "$PROJECT/CLAUDE.md"
  context_file USER.md
  context_file OWN_RULE.md "type: rule"
  # The files marked rules and not switched off, as USER.example.md is
  rules=$(cd "$PROJECT" && grep -l '^type: rule$' "$(basename "$DOTHEY")"/*.md | while IFS= read -r file; do grep -q '^ignore: true$' "$file" || printf '%s\n' "$file"; done)
  hey context:list --json
  assert_succeeded
  assert_same "$(printf '%s\n' "$(basename "$DOTHEY")/AGENTS.md" CLAUDE.md "$(basename "$DOTHEY")/USER.md" "$rules")" "$(listed instructions)"
}

# @tag f011
test_a_file_nobody_marked_is_context_and_agents_is_not() {
  context_file AGENTS.md
  context_file NEW.md
  context_file OTHER_TYPE.md "type: guide"
  hey context:list --json
  assert_contains "$(basename "$DOTHEY")/NEW.md" "$(listed files)"
  assert_contains "$(basename "$DOTHEY")/OTHER_TYPE.md" "$(listed files)"
  assert_not_contains "NEW.md" "$(listed instructions)"
  assert_not_contains "AGENTS.md" "$(listed files)"
  assert_contains "$(basename "$DOTHEY")/AGENTS.md" "$(listed instructions)"
}

# @tag f011
test_an_instruction_file_that_is_not_there_or_ignored_is_left_out() {
  harness_links CLAUDE.md
  context_file IGNORED_RULE.md "type: rule"$'\n'"ignore: true"
  hey context:list --json
  assert_not_contains CLAUDE.md "$(listed instructions)"
  assert_not_contains USER.md "$(listed instructions)"
  assert_not_contains IGNORED_RULE.md "$(listed instructions)$(listed files)"
}

# @tag f011
test_notes_and_reports_are_listed_newest_first() {
  record Notes n001--old
  touch -t 202601010001 "$DOTHEY/Notes/n001--old.md"
  record Notes n002--new
  touch -t 202601010002 "$DOTHEY/Notes/n002--new.md"
  record Reports report001-audit
  hey context:list --json
  assert_same "[{\"id\":\"n002\",\"name\":\"new\",\"path\":\"$(basename "$DOTHEY")/Notes/n002--new.md\"},{\"id\":\"n001\",\"name\":\"old\",\"path\":\"$(basename "$DOTHEY")/Notes/n001--old.md\"}]" "$(json .notes "$OUTPUT")"
  assert_same '["report001-audit"]' "$(json '[.reports[].name]' "$OUTPUT")"
  assert_same 1 "$(json .counts.reports "$OUTPUT")"
}

# @tag f011
test_tasks_still_in_play_are_listed_with_their_title_and_status() {
  local kept
  settings '"tasks": {"service": "file"}'
  hey tasks:create "Kept task" --json
  kept=$(json '.id' "$OUTPUT")
  hey tasks:create "Finished task" --json
  hey tasks:done "$(json '.id' "$OUTPUT")"
  hey context:list --json
  assert_same "[\"$kept\",\"Kept task\",\"todo\"]" "$(json '[.tasks[0].id, .tasks[0].title, .tasks[0].status]' "$OUTPUT")"
  assert_same 1 "$(json '.tasks | length' "$OUTPUT")"
  assert_contains "$(basename "$DOTHEY")/Tasks/$kept--" "$(json '.tasks[0].path' "$OUTPUT")"
}

# @tag f011
test_tasks_kept_elsewhere_are_not_listed() {
  settings '"tasks": {"service": "github"}'
  hey context:list --json
  assert_same null "$(printf '%s' "$OUTPUT" | jq -c .tasks)"
}

# @tag f011
test_the_skills_and_agents_dothey_links_are_listed_by_name() {
  local skills agents
  harness_links CLAUDE.md
  skills=$(for file in "$DOTHEY"/.core/{system,modules}/*/skills/*/SKILL.md; do [ -f "$file" ] && basename "$(dirname "$file")"; done | LC_ALL=C sort -u)
  agents=$(for file in "$DOTHEY"/.core/{system,modules}/*/agents/*.md; do [ -f "$file" ] && basename "$file" .md; done | LC_ALL=C sort -u)
  hey context:list --json
  assert_not_empty "$skills"
  assert_same "$skills" "$(json '.skills[]' "$OUTPUT")"
  assert_same "$agents" "$(json '.agents[]' "$OUTPUT")"
}

# @tag f011
test_no_skill_or_agent_is_listed_while_none_is_linked() {
  settings '"links": {"@hey:AGENTS.md": ["AGENTS.md"]}'
  hey context:list --json
  assert_same '[[],[]]' "$(json '[.skills, .agents]' "$OUTPUT")"
}

# @tag f011
test_the_project_name_and_description_are_given_as_hey_json_holds_them() {
  local name="Acme" description="A shop for things."
  settings "\"project\": {\"name\": \"$name\", \"description\": \"$description\"}"
  hey context:list --json
  assert_same "$(jq -nc --arg n "$name" --arg d "$description" '{name: $n, description: $d}')" "$(json .project "$OUTPUT")"
}

# @tag f011
test_a_project_name_missing_empty_or_not_text_is_null() {
  settings '"project": {"name": "", "description": 42}'
  hey context:list --json
  assert_same '{"name":null,"description":null}' "$(printf '%s' "$OUTPUT" | jq -c .project)"
  settings
  hey context:list --json
  assert_same '{"name":null,"description":null}' "$(printf '%s' "$OUTPUT" | jq -c .project)"
}

# @tag f011
test_a_crafted_project_description_stays_one_json_string() {
  local crafted='a"b\\c'$'\n''second'
  settings "\"project\": {\"name\": \"x\", \"description\": $(jq -nc --arg d "$crafted" '$d')}"
  hey context:list --json
  assert_same "$crafted" "$(printf '%s' "$OUTPUT" | jq -r .project.description)"
}

# @tag f011
test_a_harness_file_outside_the_project_is_never_listed() {
  harness_links ../outside.md
  printf 'x\n' > "$PROJECT/../outside.md"
  hey context:list --json
  assert_not_contains outside.md "$(listed instructions)"
}

# @tag f011
test_context_lists_active_records_newest_first_with_their_status() {
  record Decisions d001--old accepted
  touch -t 202601010001 "$DOTHEY/Decisions/d001--old.md"
  record Decisions d002--gone superseded
  record Decisions d003--new proposed
  touch -t 202601010003 "$DOTHEY/Decisions/d003--new.md"
  record Xrays x001--talk open
  printf '1. 🤖 🛎️ a\n2. 🤖 🛎️ b\n' >> "$DOTHEY/Xrays/x001--talk.md"
  record Xrays x002--settled decided
  feature_record f001--built "" "- **Owns:** src/"
  hey context:list --json
  assert_same '["d003","d001"]' "$(json '[.decisions[].id]' "$OUTPUT")"
  assert_same proposed "$(json '.decisions[0].status' "$OUTPUT")"
  assert_same "[{\"id\":\"x001\",\"name\":\"talk\",\"path\":\"$(basename "$DOTHEY")/Xrays/x001--talk.md\",\"status\":\"open\",\"waiting\":2}]" "$(json .xrays "$OUTPUT")"
  assert_same "[{\"id\":\"f001\",\"name\":\"built\",\"path\":\"$(basename "$DOTHEY")/Features/f001--built.md\",\"stage\":\"built\"}]" "$(json .features "$OUTPUT")"
}

# @tag f011
test_context_counts_every_record_of_each_kind() {
  record Decisions d001--a accepted
  record Decisions d002--b superseded
  record Notes n001--a
  settings '"tasks": {"service": "file"}'
  hey tasks:create "One task"
  hey context:list --json
  assert_same '{"decisions":2,"features":0,"notes":1,"reports":0,"tasks":1,"xrays":0}' "$(json .counts "$OUTPUT")"
}

# @tag f011
test_tasks_kept_elsewhere_are_not_counted() {
  settings '"tasks": {"service": "github"}'
  hey context:list --json
  assert_same null "$(printf '%s' "$OUTPUT" | jq -c .counts.tasks)"
}

# @tag f011
test_a_crafted_record_name_is_escaped() {
  record Decisions 'd001--a"b' accepted
  hey context:list --json
  assert_same 'a"b' "$(json '.decisions[0].name' "$OUTPUT")"
}

# @tag f011
test_the_status_gives_the_keybindings_as_set_or_the_default() {
  local own='[{"context":"Chat","bindings":{"ctrl+x p":"command:hey-status"}}]'
  hey status:show --json
  assert_same "$(jq -c .keybindings "$SOURCE_DIR/.core/hey.defaults.json")" "$(json .keybindings "$OUTPUT")"
  settings "\"keybindings\": $own"
  hey status:show --json
  assert_same "$own" "$(json .keybindings "$OUTPUT")"
  settings '"keybindings": {"ctrl+x p": "command:hey-status"}'
  hey status:show --json
  assert_same '[]' "$(json .keybindings "$OUTPUT")"
}

test_the_interface_settings_are_off_until_turned_on_one_by_one() {
  hey status:show --json
  assert_same '[{"toasts":false,"promptLine":false},{"log":false}]' "$(json '[.ui, .metrics]' "$OUTPUT")"
  settings '"ui": {"toasts": true}, "metrics": {"log": true}'
  hey status:show --json
  assert_same '[{"toasts":true,"promptLine":false},true]' "$(json '[.ui, .metrics.log]' "$OUTPUT")"
}

# --- events:rules, events:emit

test_events_rules_gives_cores_and_each_plugins() {
  local rules='{"rules": [{"id": "deploy", "on": "tool", "tool": "Bash", "field": "command", "pattern": "^deploy", "event": "deploy"}], "events": {"deploy": {"view": "line"}}}'
  bare_plugin widgets '{"description": "d"}'
  printf '%s\n' "$rules" > "$PROJECT/widgets/src/events.json"
  add_plugin acme/widgets widgets
  bare_plugin broken '{"description": "d"}'
  printf '{ nope\n' > "$PROJECT/broken/src/events.json"
  add_plugin acme/broken broken
  hey events:rules --json
  assert_succeeded
  assert_same "$(jq -S . "$SOURCE_DIR/.core/events.json")" "$(json .core "$OUTPUT" | jq -S .)"
  assert_same "[[\"acme/widgets\",$(jq -c . <<< "$rules")]]" "$(json '[.plugins[] | [.plugin, .events]]' "$OUTPUT")"
}

test_events_emit_prints_the_event_whole() {
  hey events:emit hey.work.note.added "text=Waiting for review" stage=coding
  assert_succeeded
  assert_same '["hey.work.note.added","emit",{"text":"Waiting for review","stage":"coding"}]' "$(json '[.name, .source.kind, .payload]' "$OUTPUT")"
  assert_same "$(jq -r .version "$SOURCE_DIR/.core/events.json")" "$(json .version "$OUTPUT")"
  assert_matches '^hey-' "$(json .id "$OUTPUT")"
}

test_a_name_declared_with_a_wildcard_may_be_emitted() {
  hey events:emit hey.skills.hey-xray.started skill=hey-xray
  assert_same hey.skills.hey-xray.started "$(json .name "$OUTPUT")"
}

test_events_emit_refuses_what_is_not_declared_or_not_well_formed() {
  local expected name payload
  while IFS='|' read -r expected name payload; do
    hey events:emit ${name:+"$name"} ${payload:+"$payload"}
    assert_status "$expected" "$name $payload"
    assert_empty "$OUTPUT"
  done <<'CASES'
4|hey.nothing.happened|
2||
2|hey.work;rm|
2|evil.thing.done|
2|hey.work.stage.started|coding
CASES
}
