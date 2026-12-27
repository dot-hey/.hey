# shellcheck shell=bash

# The scenarios tests of more than one file start from.

# Claude Code set up in an empty project.
scenario::claude() {
  hey setup --harness claude --yes
}

# Claude Code set up beside settings and instructions of the project's own,
# then dropped for the generic harness.
scenario::claude_dropped() {
  own_instructions CLAUDE.md
  mkdir "$PROJECT/.claude"
  printf '{"model": "opus"}\n' > "$PROJECT/$SETTINGS"
  given hey setup --harness claude --yes
  hey setup --harness agents --yes
}
