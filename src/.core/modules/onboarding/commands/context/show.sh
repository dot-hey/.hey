# shellcheck shell=bash

DESCRIPTION="Show a section of dotHey's full instructions (DOTHEY.md) by its topic."
HIDDEN=true
FOR_AGENTS=true

hey::use framework.console.output

usage() {
  cat <<EOF2
Prints the section of dotHey's full instructions ($(hey::relative "$CORE_DIR")/DOTHEY.md and REPLIES.md)
named by <topic>: the reference behind the short session context agents get.
Without a topic, lists the topics. For agents; not listed.

Usage:
  bash hey context:show [<topic>]

Arguments:
  <topic>      A section's heading in lowercase words joined by -, such as
               how-work-flows or reporting.

Options:
  -h, --help   Show this help.
EOF2
}

CONTEXT_FILES=("$CORE_DIR/DOTHEY.md" "$CORE_DIR/REPLIES.md")

# Each "## " heading of dotHey's instructions as "<topic>\t<file>\t<line>".
topics() {
  awk '/^## / { topic = tolower(substr($0, 4)); gsub(/[^a-z0-9]+/, "-", topic); gsub(/^-|-$/, "", topic); print topic "\t" FILENAME "\t" FNR }' "${CONTEXT_FILES[@]}"
}

handle() {
  local topic="${1-}" found
  [ $# -le 1 ] || framework.console.output::fail_as "$EXIT_USAGE" "context:show takes one topic."
  if [ -z "$topic" ]; then
    topics | cut -f1
    return 0
  fi
  found=$(topics | awk -F '\t' -v topic="$topic" '$1 == topic { print $2 "\t" $3; exit }')
  [ -n "$found" ] || framework.console.output::fail_as "$EXIT_NOT_FOUND" "There's no topic $topic in dotHey's instructions." "To list them, run: bash hey context:show"
  awk -v start="${found#*$'\t'}" 'NR < start { next } NR > start && (/^#{1,2} / || /^---$/) { exit } /^<!-- \/?session -->$/ { next } { print }' "${found%%$'\t'*}"
}
