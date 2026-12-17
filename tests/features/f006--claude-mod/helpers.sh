# shellcheck shell=bash
# Shared by f006's tests.

. "$(dirname -- "${BASH_SOURCE[0]}")/../f004--guarantees-dispatcher/helpers.sh"

PLUGIN=".core/harnesses/claude/plugin"

# A feature record <file> with <plan> and <map> as its Implementation Plan
# and File Map bodies (absent when empty).
feature_record() {
  {
    printf -- '---\nname: %s\ndescription: x\n---\n\n## Description\n\nx\n\n## File Map\n\n%s\n' "${1#f[0-9][0-9][0-9]--}" "${3:-None}"
    [ -z "$2" ] || printf '\n## Implementation Plan\n\n%s\n' "$2"
  } > "$DOTHEY/Features/$1.md"
}

status_value() {
  hey status:show --json
  assert_success
  json_value "$OUTPUT" "$1"
}
