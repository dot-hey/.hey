# shellcheck shell=bash
# dotHey's core skills as Claude Code lists them: the hey-core-* ones out of
# the / menu, the work skills in it, and the mod declaring where it carries
# them (f013).

# @tags f013

HIDDEN_PREFIX="hey-core-"

# Each core skill's "<name> <user-invocable value>", sorted.
invocable_of() {
  local entry value
  for entry in "$SOURCE_DIR"/.core/system/*/skills/*/SKILL.md "$SOURCE_DIR"/.core/modules/*/skills/*/SKILL.md; do
    [ -f "$entry" ] || continue
    value=$(awk 'NR == 1 && /^---$/ { front = 1; next } front && /^---$/ { exit } front && /^user-invocable:/ { sub(/^user-invocable:[ ]*/, ""); print }' "$entry")
    entry="${entry%/SKILL.md}"
    printf '%s %s\n' "${entry##*/}" "${value:-unset}"
  done | LC_ALL=C sort
}

test_every_core_setup_skill_is_out_of_the_menu() {
  assert_empty "$(invocable_of | grep "^$HIDDEN_PREFIX" | grep -v ' false$')"
}

test_every_work_skill_stays_in_the_menu() {
  assert_empty "$(invocable_of | grep -v "^$HIDDEN_PREFIX" | grep -v ' unset$')"
}

test_there_are_core_setup_skills_to_hide() {
  assert_not_empty "$(invocable_of | grep "^$HIDDEN_PREFIX")"
}

test_claude_codes_mod_declares_the_folder_it_carries_the_skills_in() {
  assert_not_empty "$(jq -r '.modSkills // empty' "$SOURCE_DIR/.core/harnesses/claude/harness.json")"
}
