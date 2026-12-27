# shellcheck shell=bash

# Rules: every top-level file of dotHey's marked type: rule (USER.md among
# them), loaded by a harness from its rules folder (f012). Data: .rules {dir,
# file, frontmatter}: with no frontmatter, each rule is linked as it is;
# with one, the transform builds a copy whose frontmatter is just those lines,
# named by file ({name}.md by default), as the folder needs to load it always.

hey::use core.harnesses.harness

HARNESS_RULES_DEFAULT_FILE="{name}.md"

core.harnesses.capabilities.rules::rows() {
  local path
  path=$(core.harnesses.harness::dir "$1" rules)
  [ -n "$path" ] || return 0
  printf 'link\t@dotheyRules\t%s\n' "$path"
}

core.harnesses.capabilities.rules::destinations() {
  core.harnesses.harness::dir "$1" rules
}

# The file name rule <name> (without .md) takes in <id>'s rules folder.
core.harnesses.capabilities.rules::file() {
  local pattern
  pattern=$(core.harnesses.harness::data "$1" .rules.file)
  pattern="${pattern:-$HARNESS_RULES_DEFAULT_FILE}"
  printf '%s\n' "${pattern//\{name\}/$2}"
}

# The frontmatter lines <id>'s rules folder needs, one a line; none when it
# reads rules as they are.
core.harnesses.capabilities.rules::frontmatter() {
  core.harnesses.harness::data "$1" '.rules.frontmatter[]'
}
