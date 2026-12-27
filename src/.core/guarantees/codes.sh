# shellcheck shell=bash

# dotHey's HEY-* codes, read from their one source: the hey-core-codes skill's
# table.

CODES_FILE="$CORE_DIR/modules/onboarding/skills/hey-core-codes/SKILL.md"
CODES_PATTERN='^(READY|HEY(-[A-Z]+)+)$'

# <code>'s row as "<meaning>\t<next step>"; fails for an unknown code.
core.guarantees.codes::row() {
  [[ "$1" =~ $CODES_PATTERN ]] || return 1
  awk -F '|' -v code="$1" '
    { field = $2; gsub(/^[ \t]+|[ \t]+$/, "", field) }
    field == code {
      meaning = $3; next_step = $4
      gsub(/^[ \t]+|[ \t]+$/, "", meaning); gsub(/^[ \t]+|[ \t]+$/, "", next_step)
      print meaning "\t" next_step; found = 1; exit
    }
    END { exit !found }
  ' "$CODES_FILE"
}

# <code> as one line: "<code>: <meaning> <next step>".
core.guarantees.codes::line() {
  local row
  row=$(core.guarantees.codes::row "$1") || { printf '%s\n' "$1"; return 0; }
  printf '%s: %s %s\n' "$1" "${row%%$'\t'*}" "${row#*$'\t'}"
}
