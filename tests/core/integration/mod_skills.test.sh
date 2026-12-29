# shellcheck shell=bash
# dotHey's core skills, loaded through Claude Code's mod while it beats for
# the session, and linked in .claude/skills/ whenever it doesn't (f013).

# @tags f013 mod link

CLAUDE_SKILLS=".claude/skills"
AGENTS_SKILLS=".agents/skills"
MOD_SKILLS=".core/harnesses/claude/plugin/skills"

# Claude Code's SessionStart for <session>, as its hook sends it.
session_started() {
  hook SessionStart "$(object hook_event_name SessionStart session_id "$1" source startup)"
}

# The mod's beat for <session>, as it sends it when it loads.
mod_beat() {
  hook ModStart "$(object hook_event_name ModStart session_id "$1")"
}

# --- Scenarios. The mod's state is in the scenario's own cache, so what led
# to it is only looked at, never gone on from.

# Claude Code and the generic harness set up, as a project linked to both.
scenario::claude_and_agents() {
  without_hooks
  stub "$LINK_RULES" core.guarantees.session::block
  chosen claude agents
  link_all
}

# Takes dotHey's link to <skill> out of Claude Code's folder.
drop_skill() {
  rm -- "${PROJECT:?}/${CLAUDE_SKILLS:?}/${1:?}"
}

kit::claude_and_agents() {
  kit::from_scenario "$1" claude_and_agents claude
}

# A session whose mod loads, over skills of the user's own, two of them where
# dotHey linked its own; then one whose mod never does. What was linked in the
# first is kept in links-with-the-mod.
scenario::mod_gone() {
  own_skill "$CLAUDE_SKILLS/team-review"
  drop_skill hey-xray
  own_skill "$CLAUDE_SKILLS/hey-xray"
  drop_skill hey-learn
  own_skill mine/hey-learn
  ln -s ../../mine/hey-learn "$PROJECT/$CLAUDE_SKILLS/hey-learn"
  given session_started s1
  given mod_beat s1
  core_links_in "$PROJECT/$CLAUDE_SKILLS" > "$PROJECT/links-with-the-mod"
  core_links_in "$PROJECT/$AGENTS_SKILLS" > "$PROJECT/agents-links-with-the-mod"
  session_started s2
}

# The names of dotHey's skills, sorted.
core_skills() {
  local entry
  for entry in "$DOTHEY"/.core/system/*/skills/*/SKILL.md "$DOTHEY"/.core/modules/*/skills/*/SKILL.md; do
    [ -f "$entry" ] || continue
    entry="${entry%/SKILL.md}"
    printf '%s\n' "${entry##*/}"
  done | LC_ALL=C sort
}

# The names of the links in <folder> that lead to one of dotHey's skills,
# sorted.
core_links_in() {
  local link target
  for link in "$1"/*; do
    [ -L "$link" ] || continue
    target=$(cd -P -- "$link" 2>/dev/null && pwd) || continue
    case "$target" in
      "$DOTHEY"/.core/system/*/skills/* | "$DOTHEY"/.core/modules/*/skills/*) printf '%s\n' "${link##*/}" ;;
    esac
  done | LC_ALL=C sort
}

# --- Golden

test_the_mod_carries_every_core_skill() {
  outcome_of claude_and_agents claude
  assert_not_empty "$(core_skills)"
  assert_same "$(core_skills)" "$(core_links_in "$DOTHEY/$MOD_SKILLS")"
}

test_an_active_mod_leaves_the_core_skills_out_of_claudes_folder_only() {
  outcome_of mod_gone claude_and_agents
  assert_file_exists "$PROJECT/links-with-the-mod"
  assert_empty "$(cat "$PROJECT/links-with-the-mod")"
  assert_same "$(core_skills)" "$(cat "$PROJECT/agents-links-with-the-mod")"
}

test_without_the_mod_the_core_skills_are_linked_in_claudes_folder() {
  outcome_of mod_gone claude_and_agents
  assert_succeeded
  assert_same "$(core_skills | grep -vx -e hey-xray -e hey-learn)" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_the_users_own_skills_stay_as_the_mod_comes_and_goes() {
  outcome_of mod_gone claude_and_agents
  assert_real "$PROJECT/$CLAUDE_SKILLS/team-review/SKILL.md"
  assert_real "$PROJECT/$CLAUDE_SKILLS/hey-xray/SKILL.md"
  assert_links_to "$PROJECT/mine/hey-learn" "$PROJECT/$CLAUDE_SKILLS/hey-learn"
}

# --- Edge

test_a_skill_gone_or_of_a_module_turned_off_is_not_in_the_mod() {
  continue_from claude_and_agents claude
  mkdir -p "$DOTHEY/.core/modules/release/skills/hey-ship" "$SCRATCH/gone"
  printf -- '---\nname: hey-ship\ndescription: Ships.\n---\n' > "$DOTHEY/.core/modules/release/skills/hey-ship/SKILL.md"
  mv "$DOTHEY/.core/modules/xrays/skills/hey-xray" "$SCRATCH/gone/"
  edit_settings '.featureFlags.release = false'
  link_all
  assert_succeeded
  assert_absent "$DOTHEY/$MOD_SKILLS/hey-ship"
  assert_absent "$DOTHEY/$MOD_SKILLS/hey-xray"
}
