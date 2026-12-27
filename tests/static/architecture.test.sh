# shellcheck shell=bash
# The layers of dotHey's core, read from its source. Each check lists what
# breaks its rule, so it passes only with nothing to list.

CORE="$SOURCE_DIR/.core"
RUNTIME_VARIABLES='\$\{?(BASE|DOTHEY_ROOT|DOTHEY_NAME|CORE_DIR|FRAMEWORK_DIR|BIN_DIR|HEY_BIN|PLUGINS_DIR|PLUGINS_LOCK|SETTINGS_FILE|SETTINGS_DEFAULTS|HOST_ENV_FILE|USER_FILE|USER_EXAMPLE_FILE|ENTRY_FILE)\b'
FUNCTION_DEFINITION='^[a-z][a-z0-9_.-]*::[a-z0-9_]+\(\)'

# Where <pattern> is in the scripts under each <path>, from the core. A path
# that's gone counts as a finding, or its check would pass for good.
search() {
  local pattern="$1" status=0
  shift
  (cd "$CORE" && grep -rnE --include='*.sh' -- "$pattern" "$@") || status=$?
  [ "$status" -le 1 ] || echo "could not search $*"
}

# The scripts under <path>, from the core, that find's <arguments> keep; with
# none, a name that isn't there, for the check to trip on.
scripts() {
  local found
  found=$(cd "$CORE" && find "$@" -name '*.sh')
  printf '%s\n' "${found:-no scripts in $1}"
}

test_the_framework_knows_nothing_about_dothey() {
  assert_empty "$(search "core\.|plugins\.|integrations\.|$RUNTIME_VARIABLES" framework/helpers framework/console framework/ui)"
}

test_the_framework_uses_only_the_public_runtime() {
  assert_empty "$(search '(kernel|paths)::|core\.' framework)"
}

test_integrations_expose_only_services() {
  assert_empty "$(scripts framework/integrations | grep -v -e /internal/ -e '/service\.sh$')"
}

test_services_never_talk_to_the_person() {
  local services
  services=$(scripts . | grep -e '/service\.sh$' -e /drivers/ | grep -v -e '-setup\.sh$')
  assert_not_empty "$services"
  # shellcheck disable=SC2086
  assert_empty "$(search 'console\.(output|prompt|terminal)::|(^|[;&|[:space:]])exit([[:space:]]+[0-9$"]|[[:space:]]*$)|read( -[a-z]+)* -[a-z]*p' $services)"
}

test_functions_are_named_after_their_module() {
  local file module found="" framework system
  framework=$(scripts framework)
  system=$(scripts system modules | grep -v -e /commands/ -e /stubs/ -e /migrations/ | grep -E '^(system|modules)/[^/]+/')
  while IFS= read -r file; do
    module="${file%.sh}"
    module="${module//\//.}"
    case "$file" in framework/*) ;; *) module="core.$module" ;; esac
    found="$found$(search "$FUNCTION_DEFINITION" "$file" | grep -vE "^([^:]+:)?[0-9]+:$module::")"
  done <<< "$framework"$'\n'"$system"
  for module in kernel paths guards; do
    found="$found$(search "$FUNCTION_DEFINITION" "system/$module.sh" | grep -vE "^([^:]+:)?[0-9]+:$module::")"
  done
  assert_empty "$found"
}

test_functions_are_defined_once() {
  assert_empty "$(scripts . | grep -v -e /commands/ -e /stubs/ -e /migrations/ | (cd "$CORE" && xargs grep -hoE "$FUNCTION_DEFINITION") | sort | uniq -d)"
}

# The files of <list> without a line for each <pattern>.
missing() {
  local list="$1" pattern
  shift
  for pattern in "$@"; do
    (cd "$CORE" && xargs grep -LE -- "$pattern") <<< "$list"
  done
}

test_commands_keep_their_contract() {
  assert_empty "$(missing "$(scripts . -path '*/commands/*' ! -path '*/stubs/*')" '^DESCRIPTION="' '^usage\(\)' '^handle\(\)')"
}

test_migrations_keep_their_contract() {
  local migrations
  migrations=$(scripts system/migrations -maxdepth 1)
  assert_empty "$(grep -vE '/[0-9]{4}-[a-z0-9-]+\.sh$' <<< "$migrations")"
  assert_empty "$(missing "$migrations" '^DESCRIPTION="' '^migrate\(\)')"
}

test_guards_only_decide() {
  assert_empty "$(search 'console\.|exit|hey::(raise|abort|use)|read -[a-z]*p|>>? *"?\$|(^|[;&|[:space:]])(rm|mv|cp|ln|mkdir) ' system/guards.sh | grep -vE '^([^:]+:)?[0-9]+: *#')"
}

test_temporary_files_come_only_from_the_fs_helper() {
  assert_empty "$(search '(^|[^a-z_])mktemp( |$|\))' . | grep -v '^\./framework/helpers/fs\.sh:')"
}

test_icons_are_defined_only_in_the_theme() {
  assert_empty "$(search '^[[:space:]]*(local )?[A-Z_]*(ICON|GLYPH|SPINNER_FRAMES)[A-Z_]*=\(?["'"'"'][^$]' . | grep -v '^\./framework/ui/theme\.sh:')"
}

# --- What ships

# @tag f003
test_the_defaults_hold_no_state() {
  assert_same '[null,null]' "$(jq -c '[.setup, .state]' "$CORE/hey.defaults.json")"
}

# @tag f004
test_the_rule_files_ship_marked_as_rules() {
  local file
  for file in RULES.md SECURITY.md STANDARDS.md TESTING.md; do
    assert_same "type: rule" "$(sed -n '2,/^---$/p' "$SOURCE_DIR/$file" | grep '^type:')" "$file"
  done
}

# @tag f005
test_the_reply_format_has_one_source_that_is_an_output_style() {
  local front
  front=$(sed -n '2,/^---$/p' "$CORE/REPLIES.md")
  assert_contains "name: dotHey" "$front"
  assert_contains "keep-coding-instructions: true" "$front"
  assert_same REPLIES.md "$(cd "$CORE" && grep -lF "✅ <outcome" ./*.md | sed 's|^\./||')"
}

# @tag f006
test_claudes_mod_names_its_hooks_module() {
  local plugin="$CORE/harnesses/claude/plugin" module
  assert_same dothey "$(jq -r .name "$plugin/.claude-plugin/plugin.json")"
  module=$(jq -r '.modules[]' "$plugin/hooks/hooks.json")
  assert_not_empty "$module"
  assert_file_exists "$plugin/hooks/$module"
}

# The mod's tests can't read outside the mod, so they have a copy.
# @tag f006
test_the_mods_copy_of_the_events_is_current() {
  assert_same "export default $(cat "$CORE/events.json")" "$(cat "$CORE/harnesses/claude/plugin/tests/events.fixture.js")"
}
