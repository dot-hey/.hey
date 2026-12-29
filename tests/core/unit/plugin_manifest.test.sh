# shellcheck shell=bash
# What a plugin may be, checked before it's added.

# @tags plugins

set_up() {
  continue_from plugin_scaffolded
}

scenario::plugin_scaffolded() {
  hey plugins:new acme/widgets
}

# Checks acme/widgets in each <directory>, in one run: "<directory> taken" or
# "<directory> refused" each.
check_each() {
  core 'hey::use core.system.plugins.service core.system.plugins.manifest
    for directory in "$@"; do
      (core.system.plugins.service::fetch acme/widgets "" "$directory" && core.system.plugins.manifest::validate "$PLUGIN_SOURCE" acme/widgets) >/dev/null 2>&1 \
        && echo "$directory taken" || echo "$directory refused"
    done' "$@"
}

# A copy of the scaffolded plugin in <directory>, taken as it is.
variant() {
  cp -R "$PROJECT/widgets" "$PROJECT/$1"
}

test_a_scaffolded_plugin_is_taken() {
  validate_plugin acme/widgets widgets
  assert_succeeded
}

test_what_a_manifest_may_name_is_decided_by_the_guards() {
  core 'while IFS="|" read -r predicate value expected; do
      case "$predicate" in origin) set -- "$value" acme/widgets ;; *) set -- "$value" ;; esac
      "guards::plugin_$predicate" "$@" && echo "$predicate|$value|taken" || echo "$predicate|$value|refused"
    done <<< "$1"' "$(policy_cases)"
  assert_same "$(policy_cases)" "$OUTPUT"
}

policy_cases() {
  cat <<'CASES'
origin|plugin.json|taken
origin|@plugin:acme.widgets:commands|taken
origin|@hey:RULES.md|taken
origin|@dotheySkills|taken
origin|../x|refused
origin|@plugin:acme.widgets:../x|refused
origin|@plugin:other.x:skills|refused
origin|@hey:hey.json|refused
origin|@hey:Notes/x.md|refused
origin|@module:notes:skills|refused
origin|@pluginsSkills|refused
destination|conf/widgets.json|taken
destination|../outside|refused
destination|.git/config|refused
destination|.hey/x|refused
destination|hey|refused
destination|.env|refused
destination|.env/x|refused
append_destination|.hey/STANDARDS.md|taken
append_destination|.hey/Notes/x.md|refused
append_destination|.hey/hey.json|refused
append_destination|.git/config|refused
append_destination|.env|refused
append_destination|.env/x.md|refused
CASES
}

test_an_entry_the_guards_refuse_or_that_names_nothing_refuses_the_plugin() {
  local entry index=0 directories=() expected=""
  while IFS= read -r entry; do
    index=$((index + 1))
    variant "case$index"
    manifest "case$index" "$entry"
    directories+=("case$index")
    expected="${expected}case$index refused"$'\n'
  done <<'CASES'
link:../x->y
link:plugin.json->fine.json->.git/config
link:missing.conf->x
append:plugin.json->@hey:hey.json
append:commands->y
CASES
  check_each "${directories[@]}"
  assert_same "${expected%$'\n'}" "$OUTPUT"
}

test_every_kind_of_entry_a_manifest_may_declare_is_taken() {
  manifest widgets "append:plugin.json->@hey:STANDARDS.md->AGENTS.md" "link:skills/*->x" "link:@hey:RULES.md->rules.md" \
    "link:@plugin:acme.widgets:commands->cmd" "link:@dotheySkills->.h/skills"
  validate_plugin acme/widgets widgets
  assert_succeeded
}

test_a_manifest_is_an_object_whose_keys_have_their_type() {
  local document index=0 directories=() expected=""
  while IFS='|' read -r verdict document; do
    index=$((index + 1))
    bare_plugin "case$index" "$document"
    directories+=("case$index")
    expected="${expected}case$index $verdict"$'\n'
  done <<CASES
taken|{"description": "Only this is needed."}
taken|{"description": "d", "links": ["a->b"], "x-notes": {"any": "thing"}}
refused|{"requires": $(plugin_api)}
refused|{"description": "d", "requires": $(($(plugin_api) + 1))}
refused|{"description": "d", "requires": 1}
refused|REQUIRES=2
refused|[1]
refused|{"description": "d", "link": "a->b"}
refused|{"description": "d", "link": {"plugin.json": "x"}}
refused|{"description": "d", "depends": "jq"}
refused|{"description": "d", "settings": []}
refused|{"description": "d", "settings": {"Bad_Key": 1}}
refused|{"description": "d", "settings": {"url": "@env:URL"}}
CASES
  check_each "${directories[@]}"
  assert_same "${expected%$'\n'}" "$OUTPUT"
}

test_files_out_of_the_layout_are_refused() {
  variant deep_command
  mkdir -p "$PROJECT/deep_command/src/commands/a/b"
  : > "$PROJECT/deep_command/src/commands/a/b/deep.sh"
  variant git_stub
  mkdir -p "$PROJECT/git_stub/src/stubs/.git/hooks"
  printf 'theirs\n' > "$PROJECT/git_stub/src/stubs/.git/hooks/pre-commit.stub"
  variant with_a_link
  ln -s ../../../elsewhere "$PROJECT/with_a_link/src/context/LINK.md"
  mkdir "$PROJECT/no_dothey_folder"
  check_each widgets deep_command git_stub with_a_link no_dothey_folder
  assert_same $'widgets taken\ndeep_command refused\ngit_stub refused\nwith_a_link refused\nno_dothey_folder refused' "$OUTPUT"
}

test_an_owner_may_not_be_named_as_a_command_of_dotheys() {
  validate_plugin tasks/widgets widgets
  assert_status 1
  assert_contains tasks "$ERRORS"
}

# --- Names

test_a_plugin_is_read_from_its_name_or_its_github_url() {
  core 'hey::use core.system.plugins.manifest
    while IFS="|" read -r given _; do
      id=$(core.system.plugins.manifest::id "$given" 2>/dev/null) || { echo "$given|refused"; continue; }
      core.system.plugins.manifest::parse "$given"
      echo "$given|$id $PLUGIN_REPOSITORY [$PLUGIN_SPEC_REF]"
    done <<< "$1"' "$(name_cases)"
  assert_same "$(name_cases)" "$OUTPUT"
}

name_cases() {
  cat <<'CASES'
acme/Widgets.git|acme/widgets acme/Widgets []
acme/my.plugin|acme/my.plugin acme/my.plugin []
acme/my_plugin@release/v1@2|acme/my_plugin acme/my_plugin [release/v1@2]
acme/_w|acme/_w acme/_w []
acme/w@fix#12|acme/w acme/w [fix#12]
https://github.com/acme/widgets/?tab=readme#top|acme/widgets acme/widgets []
https://github.com/acme/widgets/tree/feature/a-b|acme/widgets acme/widgets [feature/a-b]
https://github.com/acme/widgets/commit/0123abc|acme/widgets acme/widgets [0123abc]
https://github.com/ACME/Widgets|acme/widgets ACME/Widgets []
git@github.com:acme/widgets.git|acme/widgets acme/widgets []
https://gitlab.com/acme/widgets|refused
acme/w/blob/main/README.md|refused
acme/..|refused
-acme/w|refused
acme-/w|refused
acme--x/w|refused
acme/w@|refused
widgets|refused
CASES
}
