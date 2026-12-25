# shellcheck shell=bash

# What dotHey's own interface reads of the project's records: a feature's
# stage, and each kind of record newest first.

hey::use framework.helpers.frontmatter

# A feature record's stage from its sections: built (a File Map, no plan),
# planned (a plan), or documented.
core.modules.onboarding.service::stage_of() {
  awk '
    /^## / { section = substr($0, 4); next }
    section == "Implementation Plan" && /[^[:space:]]/ && $0 != "None" { plan = 1 }
    section == "File Map" && /[^[:space:]]/ && $0 != "None" { map = 1 }
    END { print (plan ? "planned" : (map ? "built" : "documented")) }
  ' "$1"
}

# The <prefix>NNN--<slug>.md records in <dir>, newest first, one path a line.
core.modules.onboarding.service::newest_first() {
  local file files=()
  for file in "$1/$2"[0-9][0-9][0-9]--*.md; do
    [ -f "$file" ] && files+=("$file")
  done
  [ ${#files[@]} -gt 0 ] || return 0
  ls -1t -- "${files[@]}"
}
