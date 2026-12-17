#!/usr/bin/env bash

DESCRIPTION="Mark RULES.md, SECURITY.md, and STANDARDS.md as rules (type: rule), so dotHey gives them to agents as rules."

hey::use framework.helpers.frontmatter framework.helpers.fs

# Adds type: rule to each file's frontmatter, unless it has a type already
# (the user's choice) or no frontmatter.
migrate() {
  local name file
  for name in RULES.md SECURITY.md STANDARDS.md; do
    file="$DOTHEY_ROOT/$name"
    [ -f "$file" ] && framework.helpers.frontmatter::exists "$file" || continue
    [ -z "$(framework.helpers.frontmatter::field "$file" type)" ] || continue
    awk 'NR > 1 && !done && $0 == "---" { print "type: rule"; done = 1 } { print }' "$file" | framework.helpers.fs::replace "$file" || return 1
  done
}
