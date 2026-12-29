# shellcheck shell=bash
# The commands agents and dotHey's own interface run, by the JSON they give.

# @tags f004 f006 f007 f014 status

set_up() {
  project::new
}

test_what_context_show_and_codes_explain_do_not_know_is_not_found() {
  hey context:show nope
  assert_status 4
  hey codes:explain HEY-NOPE
  assert_status 4
  hey codes:explain HEY-SETUP --json
  assert_same HEY-SETUP "$(json .code "$OUTPUT")"
}

# --- Records, as fixtures

# A record <dir>/<name>.md with the frontmatter <status>, changed on the
# <day>th.
record() {
  mkdir -p "$DOTHEY/$1"
  printf -- '---\nname: x\ndescription: x\n%s---\n\nx\n' "${3:+status: $3$'\n'}" > "$DOTHEY/$1/$2.md"
  touch -t "202601${4:-01}0000" "$DOTHEY/$1/$2.md"
}

# The feature record <name>, with <plan> and <map> as its sections, changed on
# the <day>th.
feature_record() {
  {
    printf -- '---\nname: x\ndescription: x\n---\n\n## Description\n\nx\n\n## File Map\n\n%s\n' "${3:-None}"
    [ -z "$2" ] || printf '\n## Implementation Plan\n\n%s\n' "$2"
  } > "$DOTHEY/Features/$1.md"
  touch -t "202601${4:-01}0000" "$DOTHEY/Features/$1.md"
}

# A context file <name> at the top of dotHey's folder, with <frontmatter>.
context_file() {
  printf -- '---\nname: x\ndescription: x\n%s---\n\nx\n' "${2:+$2$'\n'}" > "$DOTHEY/$1"
}

# --- status:show

# @tag f008
# @tag f011
test_the_status_gives_the_interface_the_settings_it_follows() {
  local bindings='[{"context":"Chat","bindings":{"ctrl+x p":"command:hey-status"}}]' setup='{"harnesses":["claude"],"pending":["context"]}'
  settings "\"keybindings\": $bindings, \"tests\": {\"commands\": [\"./check.sh\"]}, \"ui\": {\"toasts\": true}, \"metrics\": {\"log\": true}"
  edit_settings ".state.version = \"9.8.7\" | .state.setup = $setup"
  hey status:show --json
  assert_succeeded
  assert_same "[\"9.8.7\",$setup,$bindings,[\"./check.sh\"],{\"toasts\":true,\"promptLine\":false,\"answerLine\":false},true,null]" \
    "$(json '[.version, .setup, .keybindings, .tests.commands, .ui, .metrics.log, .feature]' "$OUTPUT")"
}

# @tag f008
# @tag f011
test_a_status_with_nothing_set_or_out_of_shape_is_still_whole() {
  settings '"keybindings": {"ctrl+x p": "x"}, "tests": {"commands": "./check.sh"}'
  hey status:show --json
  assert_succeeded
  assert_same '[null,{"harnesses":[],"pending":[]},[],[],{"toasts":false,"promptLine":false,"answerLine":false},false]' \
    "$(json '[.version, .setup, .keybindings, .tests.commands, .ui, .metrics.log]' "$OUTPUT")"
}

test_the_feature_changed_last_is_shown_with_its_stage() {
  feature_record f001--built "" "- **Owns:** src/" 02
  feature_record 'f002--a"b' "1. Do it." "" 03
  hey status:show --json
  assert_same '{"id":"f002","name":"a\"b","stage":"planned"}' "$(json .feature "$OUTPUT")"
}

# --- context:list

CRAFTED='a"b\\c'$'\n''second'

# A project with something of every kind to list, and as much to leave out.
scenario::documented() {
  settings "\"tasks\": {\"service\": \"file\"}, \"project\": {\"name\": \"Acme\", \"description\": $(jq -nc --arg d "$CRAFTED" '$d')}, \"links\": {
    \"@hey:AGENTS.md\": [\"AGENTS.md\"], \"@dotheySkills\": [\".claude/skills/\"], \"@dotheyAgents\": [\".claude/agents\"],
    \"append\": {\"@harness:claude:imports/CLAUDE.md\": [\"CLAUDE.md\", \"../outside.md\", \"missing.md\"]}}"
  printf 'x\n' | tee "$PROJECT/CLAUDE.md" > "$PROJECT/../outside.md"
  context_file USER.md
  context_file OWN_RULE.md "type: rule"
  context_file IGNORED_RULE.md "type: rule"$'\n'"ignore: true"
  context_file NEW.md
  record Notes n001--old "" 01
  record Notes n002--new "" 02
  record Decisions 'd001--a"b' accepted 01
  record Decisions d002--gone superseded 02
  record Decisions d003--new proposed 03
  record Xrays x001--talk open
  printf '1. 🤖 🛎️ a\n2. 🤖 🛎️ b\n' >> "$DOTHEY/Xrays/x001--talk.md"
  record Xrays x002--settled decided
  feature_record f001--built "" "- **Owns:** src/"
  task_file t001 "Kept task" todo
  task_file t002 "Finished task" "done"
  hey context:list --json
}

# The names of the files in <list> of the listing, one per line.
listed() {
  json ".$1[].path" "$OUTPUT" | sed 's|.*/||'
}

# @tag f011
test_instructions_come_in_order_without_what_is_missing_ignored_or_outside() {
  outcome_of documented
  assert_succeeded
  assert_same "AGENTS.md CLAUDE.md USER.md" "$(listed instructions | head -n 3 | joined)"
  assert_same "OWN_RULE.md RULES.md SECURITY.md STANDARDS.md TESTING.md" "$(listed instructions | tail -n +4 | joined --sorted)"
}

# @tag f011
test_a_file_nobody_marked_is_context() {
  outcome_of documented
  assert_contains NEW.md "$(listed files)"
  assert_same 0 "$(listed files | grep -cxE 'AGENTS.md|IGNORED_RULE.md|OWN_RULE.md')"
}

# @tag f011
test_active_records_are_listed_newest_first() {
  outcome_of documented
  assert_same '[["n002","n001"],["d003","d001"],["x001"],["f001"]]' "$(json '[.notes, .decisions, .xrays, .features | map(.id)]' "$OUTPUT")"
  assert_same '["a\"b",2,"built"]' "$(json '[.decisions[1].name, .xrays[0].waiting, .features[0].stage]' "$OUTPUT")"
}

# @tag f011
test_tasks_still_in_play_are_listed() {
  outcome_of documented
  assert_same '[["t001","Kept task","todo"]]' "$(json '.tasks | map([.id, .title, .status])' "$OUTPUT")"
}

# @tag f011
test_every_record_of_each_kind_is_counted() {
  outcome_of documented
  assert_same '{"decisions":3,"features":1,"notes":2,"reports":0,"tasks":2,"xrays":2}' "$(json .counts "$OUTPUT")"
}

# @tag f011
test_the_skills_dothey_links_are_listed() {
  outcome_of documented
  assert_contains hey-core-onboarding "$(json '.skills[]' "$OUTPUT")"
}

# @tag f011
test_a_crafted_project_description_stays_one_json_string() {
  outcome_of documented
  assert_same "$CRAFTED" "$(json .project.description "$OUTPUT")"
}

# @tag f011
test_what_is_kept_elsewhere_unlinked_or_no_text_is_not_listed() {
  settings '"tasks": {"service": "github"}, "links": {"@hey:AGENTS.md": ["AGENTS.md"]}, "project": {"name": "", "description": 42}'
  hey context:list --json
  assert_succeeded
  assert_same '[null,null,[],[],{"name":null,"description":null}]' "$(json '[.tasks, .counts.tasks, .skills, .agents, .project]' "$OUTPUT")"
}

# --- events:rules, events:emit

test_events_rules_gives_cores_and_each_plugins() {
  local rules='{"rules": [{"id": "deploy", "on": "tool", "tool": "Bash", "field": "command", "pattern": "^deploy", "event": "deploy"}], "events": {"deploy": {"view": "line"}}}'
  bare_plugin widgets '{"description": "d"}'
  printf '%s\n' "$rules" > "$PROJECT/widgets/src/events.json"
  placed_plugin acme/widgets widgets
  bare_plugin broken '{"description": "d"}'
  printf '{ nope\n' > "$PROJECT/broken/src/events.json"
  placed_plugin acme/broken broken
  hey events:rules --json
  assert_succeeded
  assert_not_empty "$(json .core "$OUTPUT")"
  assert_same "[[\"acme/widgets\",$(jq -c . <<< "$rules")]]" "$(json '[.plugins[] | [.plugin, .events]]' "$OUTPUT")"
}

# The Claude Code mod turns the theme's spinner, whatever the terminal draws.
test_events_rules_gives_the_themes_spinner() {
  local theme
  core 'hey::use framework.ui.theme
    printf "%s\n" "$((UI_SPINNER_REDRAW_MS * UI_SPINNER_HOLD))" "${UI_SPINNER_FRAMES[@]}"'
  theme=$(jq -Rsc 'split("\n") | map(select(. != "")) | [.[1:], (.[0] | tonumber)]' <<< "$OUTPUT")
  hey events:rules --json
  assert_succeeded
  assert_same "$theme" "$(json '[.spinner.frames, .spinner.ms]' "$OUTPUT")"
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

# --- work:start

# @tag f014
test_work_start_prints_the_plan_as_an_event() {
  hey work:start 'Fix "the" login; $(id)' --stages coding,verifying
  assert_succeeded
  assert_same '["hey.work.started",{"title":"Fix \"the\" login; $(id)","stages":"coding,verifying"}]' "$(head -n 1 <<< "$OUTPUT" | jq -c '[.name, .payload]')"
}

# @tag f014
test_work_start_as_json_gives_each_stages_guide() {
  hey work:start "Fix login" --stages verifying,coding --json
  assert_succeeded
  assert_same '["verifying","coding"]' "$(json '[.guides[].stage]' "$OUTPUT")"
  assert_same "$(jq -c '[.stages[] | select(.id == "coding") | .guide]' "$SOURCE_DIR/.core/events.json")" "$(json '[.guides[] | select(.stage == "coding") | .guide]' "$OUTPUT")"
}

# @tag f014
test_a_stage_planned_twice_counts_once() {
  hey work:start "Fix login" --stages coding,coding --json
  assert_same coding "$(json .payload.stages "$OUTPUT")"
}

# @tag f014
test_work_start_refuses_what_it_can_not_plan() {
  local title stages
  while IFS='|' read -r title stages; do
    hey work:start ${title:+"$title"} ${stages:+--stages "$stages"}
    assert_status 2 "$title $stages"
    assert_empty "$OUTPUT"
  done <<'CASES'
|coding
 |coding
Fix login|
Fix login|,
Fix login|dancing
Fix login|coding,done
Fix login|exploring
Fix login|coding;id
CASES
}

# @tag f014
test_a_title_of_several_lines_is_still_one_event() {
  hey work:start $'Fix\nlogin\t\033[31m' --stages coding
  assert_succeeded
  assert_same '"hey.work.started"' "$(head -n 1 <<< "$OUTPUT" | jq -c .name)"
}
