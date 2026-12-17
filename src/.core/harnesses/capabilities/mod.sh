# shellcheck shell=bash

# Mod: the harness's own plugin (.core/harnesses/<id>/plugin/), linked where
# the harness loads it without an install (for Claude Code, a @skills-dir
# plugin). Data: .mod, the path it's linked as.

hey::use core.harnesses.harness

core.harnesses.capabilities.mod::rows() {
  local path
  path=$(core.harnesses.harness::data "$1" .mod)
  [ -z "$path" ] || printf 'link\t@hey:.core/harnesses/%s/plugin\t%s\n' "$1" "$path"
}

core.harnesses.capabilities.mod::destinations() {
  core.harnesses.harness::data "$1" .mod
}
