# shellcheck shell=bash

# The scenarios tests of more than one file start from.

# Where scenario <name> led from <kit>, as the kit in <place>, so that other
# scenarios start there instead of getting there again.
kit::from_scenario() {
  scenario::load "$2" "$3"
  [ "$STATUS" -eq 0 ] || return 1
  cp -a "$ONCE/project/." "$1"
}

kit::claude_set_up() {
  kit::from_scenario "$1" claude claude
}

# Claude Code set up in an empty project. That every event gets its hook is
# tested in unit/harness_settings, and a session with them all in e2e/journeys.
scenario::claude() {
  with_few_hooks
  hey setup --harness claude --yes
}

# Claude Code set up beside instructions, a skill, a doc, and links of the
# project's own.
scenario::beside_own() {
  own_instructions CLAUDE.md
  own_skill .claude/skills/mine
  printf '# Ideas\n' > "$PROJECT/IDEAS.md"
  links "link:@hey:AGENTS.md->AGENTS.md" "link:@hey:RULES.md->rules.md"
  with_few_hooks
  stub "$LINK_MOD_SKILLS" "$LINK_RULES"
  hey setup --harness claude --type parallel --yes
}

kit::beside_own() {
  kit::from_scenario "$1" beside_own claude
}

# From there, with settings of the project's own, Claude Code dropped for the
# generic harness.
scenario::claude_dropped() {
  jq '.model = "opus"' "$PROJECT/$SETTINGS" > "$SCRATCH/settings" && cp "$SCRATCH/settings" "$PROJECT/$SETTINGS"
  hey setup --harness agents --yes
}
