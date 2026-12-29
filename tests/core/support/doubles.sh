# shellcheck shell=bash

# What stands in for dotHey's slow steps where they aren't what a test is
# about: any function made to do nothing, a choice saved without setup, a linker
# that links nothing, a harness with no hooks to merge, a plugin put in place
# rather than installed. All of it is done to the test's own copy of dotHey.

LINK_SERVICE="core.system.link.service"
# What linking does besides the links map's own entries.
LINK_HOOKS="$LINK_SERVICE::plan_hooks"
LINK_MOD_SKILLS="$LINK_SERVICE::plan_mod_skills"
LINK_RULES="$LINK_SERVICE::rule_mappings"
LINK_PRUNING="$LINK_SERVICE::plan_pruning"

# Makes each <function> of dotHey's return at once, in this project's copy.
stub() {
  local function file
  for function in "$@"; do
    case "$function" in
      hey::*) file="system/boot" ;;
      kernel::*) file="system/kernel" ;;
      *) file="${function%%::*}"; file="${file#core.}"; file="${file//.//}" ;;
    esac
    file="$DOTHEY/.core/$file.sh"
    awk -v header="$function() {" '{ print } $0 == header { print "  return 0"; found = 1 } END { exit !found }' "$file" > "$SCRATCH/stubbed" \
      || { bashunit::fail "there's no $function to stub"; exit 1; }
    cp "$SCRATCH/stubbed" "$file"
  done
}

# No owner's commands run unprefixed, as if the settings had been read.
no_unprefixed_owners() {
  local file="$DOTHEY/.core/system/kernel.sh"
  sed -e 's/^KERNEL_UNPREFIXED_READ=false$/KERNEL_UNPREFIXED_READ=true/' -e 's/^KERNEL_UNPREFIXED=""$/KERNEL_UNPREFIXED=" "/' "$file" > "$SCRATCH/kernel" \
    && cp "$SCRATCH/kernel" "$file"
}

# The skills the tests name; every other one would only be linked beside them.
# What else their folders hold stays, such as the records' templates.
few_skills() {
  local skill
  for skill in "$DOTHEY"/.core/*/*/skills/*/; do
    skill="${skill%/}"
    case "${skill##*/}" in
      hey-core-codes | hey-core-onboarding | hey-core-tools | hey-create-task | hey-xray | hey-learn) ;;
      *) rm -f -- "$skill/SKILL.md" ;;
    esac
  done
  # git keeps no empty folder, so a core committed and checked out has none
  find "$DOTHEY/.core" -type d -empty -delete
}

# What bash hey link -y does, without the command around it.
link_all() {
  core 'paths::read_flags
    hey::use core.system.link.service core.system.link.console
    core.system.link.service::plan false ""
    core.system.link.service::count_changes
    core.system.link.console::print_errors
    core.system.link.service::apply
    core.system.link.console::print_errors
    [ "$LINK_FAILURES" -eq 0 ]'
}

# The choice of <harness…> as setup saves it, in the settings only: nothing is
# scanned, moved, or linked.
chosen() {
  given core 'hey::use core.modules.setup.service
    core.modules.setup.service::harnesses
    core.modules.setup.service::plan_map "$1" "$SETUP_IDS"
    core.modules.setup.service::write_map "$SETUP_ROWS"
    core.modules.setup.service::save "$1" parallel context' "$*"
}

# Claude Code's data in this project, changed by the jq <filter>.
claude_data() {
  local data="$DOTHEY/.core/harnesses/claude/harness.json"
  jq "$1" "$data" > "$SCRATCH/data.json" && cp "$SCRATCH/data.json" "$data"
}

# Claude Code with no hooks of dotHey's, so linking has no settings to merge.
without_hooks() {
  claude_data 'del(.hooks)'
}

# With hooks for few of its events: a session's start, those around a call,
# and two of the log's, a session's end among them.
with_few_hooks() {
  claude_data '.hooks.events = ["PreToolUse", "PostToolUse", "SessionStart"] | .hooks.record.events = ["SessionEnd", "Stop"]'
}

# bash hey link in this project, answering <failures> without linking.
double_link() {
  printf 'DESCRIPTION="Double."\nusage() { :; }\nhandle() { echo '"'"'{"failed":%s}'"'"'; [ %s -eq 0 ]; }\n' "$1" "$1" \
    > "$DOTHEY/.core/system/link/commands/link.sh"
}

# The plugin <name> as installed from <directory>, its suggestions unwritten.
placed_plugin() {
  local name="$1" lock="$DOTHEY/.plugins/plugins-lock.json" entries="[]"
  mkdir -p "$DOTHEY/.plugins/${name%/*}"
  cp -R "$PROJECT/$2/src" "$DOTHEY/.plugins/$name"
  [ ! -f "$lock" ] || entries=$(jq -c .plugins "$lock")
  jq -n --argjson entries "$entries" --arg id "$name" --arg from "$2" \
    '{plugins: ($entries + [{id: $id, origin: "path:\($from)", ref: "", commit: "", directory: ($id | split("/")[1])}])}' > "$lock"
}

# Has update take what it downloads from <repository>, with the latest at
# refs/dothey/new, in place of dotHey's remote.
double_download() {
  local file="$DOTHEY/.core/system/update/service.sh" header="core.system.update.service::download() {"
  awk -v header="$header" -v copy="  cp -R -- '$1/.' \"\$UPDATE_REPOSITORY\"; return" '{ print } $0 == header { print copy; found = 1 } END { exit !found }' "$file" > "$SCRATCH/doubled" \
    || { bashunit::fail "there's no $header to double"; exit 1; }
  cp "$SCRATCH/doubled" "$file"
}
