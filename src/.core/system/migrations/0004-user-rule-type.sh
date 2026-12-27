#!/usr/bin/env bash

DESCRIPTION="Mark USER.md as a rule (type: rule), so your harness loads your preferences with the project's rules, while they still rank below them."

hey::use framework.helpers.frontmatter framework.helpers.fs

# Adds type: rule to USER.md's frontmatter, unless it has a type already (the
# user's choice), no frontmatter, or is a link: a USER.md kept elsewhere is
# the user's to change.
migrate() {
  local file="$USER_FILE"
  [ -f "$file" ] && [ ! -L "$file" ] && framework.helpers.frontmatter::exists "$file" || return 0
  [ -z "$(framework.helpers.frontmatter::field "$file" type)" ] || return 0
  awk 'NR > 1 && !done && $0 == "---" { print "type: rule"; done = 1 } { print }' "$file" | framework.helpers.fs::replace "$file"
}
