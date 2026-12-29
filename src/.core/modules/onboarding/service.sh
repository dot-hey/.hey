# shellcheck shell=bash

# What dotHey's own interface reads of the project's records (a feature's
# stage, and each kind of record newest first), and the events it's told.

hey::use framework.helpers.frontmatter framework.helpers.json

# Event <name> as JSON on one line, its payload the <key> <value> pairs after
# <version>.
core.modules.onboarding.service::envelope() {
  local name="$1" version="$2" payload=""
  shift 2
  while [ $# -ge 2 ]; do
    payload="$payload${payload:+,}$(framework.helpers.json::string "$1"):$(framework.helpers.json::string "$2")"
    shift 2
  done
  printf '{"name":%s,"id":%s,"time":%s,"version":%s,"source":{"kind":"emit"},"payload":{%s}}\n' \
    "$(framework.helpers.json::string "$name")" \
    "$(framework.helpers.json::string "hey-$(date +%s)-$$-$RANDOM")" \
    "$(framework.helpers.json::string "$(date -u +%Y-%m-%dT%H:%M:%SZ)")" \
    "$version" "$payload"
}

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
