# shellcheck shell=bash
# dotHey's core skills, loaded through Claude Code's mod while it beats for
# the session, and linked in .claude/skills/ whenever it doesn't (f013).

# @tags f013

CLAUDE_SKILLS=".claude/skills"
AGENTS_SKILLS=".agents/skills"
MOD_SKILLS=".core/harnesses/claude/plugin/skills"

# Claude Code and the generic harness set up, as a project linked to both.
scenario::claude_and_agents() {
  hey setup --harness claude,agents --yes
}

set_up() {
  continue_from claude_and_agents full
}

# Claude Code's SessionStart for <session>, as its hook sends it.
session_started() {
  hook SessionStart "$(object hook_event_name SessionStart session_id "$1" source startup)"
}

# The mod's beat for <session>, as it sends it when it loads.
mod_beat() {
  hook ModStart "$(object hook_event_name ModStart session_id "$1")"
}

# A session <session> whose mod loads, either side first.
mod_session() {
  given session_started "$1"
  given mod_beat "$1"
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
  assert_same "$(core_skills)" "$(core_links_in "$DOTHEY/$MOD_SKILLS")"
}

test_an_active_mod_leaves_the_core_skills_out_of_claudes_folder() {
  mod_session s1
  assert_empty "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_the_projects_own_skills_stay_with_the_mod_active() {
  own_skill "$CLAUDE_SKILLS/team-review"
  mod_session s1
  assert_real "$PROJECT/$CLAUDE_SKILLS/team-review/SKILL.md"
}

test_other_harnesses_keep_the_core_skills_with_the_mod_active() {
  mod_session s1
  assert_same "$(core_skills)" "$(core_links_in "$PROJECT/$AGENTS_SKILLS")"
}

test_without_the_mod_the_core_skills_are_linked_in_claudes_folder() {
  given mod_session s1
  session_started s2
  assert_succeeded
  assert_same "$(core_skills)" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_the_mod_beating_before_the_session_hook_ends_the_same() {
  given mod_beat s1
  given session_started s1
  assert_empty "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_linking_by_hand_keeps_what_the_mods_state_says() {
  mod_session s1
  hey link -y
  assert_succeeded
  assert_empty "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

# --- Edge

test_the_mod_coming_back_removes_the_links() {
  given session_started s1
  mod_session s2
  assert_empty "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_a_heartbeat_from_an_earlier_session_doesnt_count() {
  given mod_session s1
  session_started s2
  assert_same "$(core_skills)" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_a_cache_that_cant_be_written_links_the_skills() {
  given mod_session s1
  rm -rf -- "$XDG_CACHE_HOME"
  printf 'not a folder\n' > "$XDG_CACHE_HOME"
  session_started s2
  assert_same "$(core_skills)" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_a_session_hook_without_a_session_changes_nothing() {
  local before
  given mod_session s1
  before=$(core_links_in "$PROJECT/$CLAUDE_SKILLS")
  hook SessionStart "$(object hook_event_name SessionStart source startup)"
  assert_succeeded
  assert_same "$before" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}

test_a_skill_of_a_module_turned_off_is_not_in_the_mod() {
  mkdir -p "$DOTHEY/.core/modules/release/skills/hey-ship"
  printf -- '---\nname: hey-ship\ndescription: Ships.\n---\n' > "$DOTHEY/.core/modules/release/skills/hey-ship/SKILL.md"
  edit_settings '.featureFlags.release = false'
  hey link -y
  assert_succeeded
  assert_absent "$DOTHEY/$MOD_SKILLS/hey-ship"
}

test_a_skill_gone_from_the_core_leaves_the_mod() {
  mkdir "$SCRATCH/gone"
  mv "$DOTHEY/.core/modules/xrays/skills/hey-xray" "$SCRATCH/gone/"
  hey link -y
  assert_succeeded
  assert_absent "$DOTHEY/$MOD_SKILLS/hey-xray"
}

# --- Adversarial

test_a_users_own_folder_at_a_core_skills_name_is_kept() {
  given session_started s1
  rm -- "$PROJECT/$CLAUDE_SKILLS/hey-xray"
  own_skill "$CLAUDE_SKILLS/hey-xray"
  mod_session s2
  assert_real "$PROJECT/$CLAUDE_SKILLS/hey-xray/SKILL.md"
}

test_a_users_own_link_at_a_core_skills_name_is_kept() {
  given session_started s1
  own_skill mine/hey-xray
  rm -- "$PROJECT/$CLAUDE_SKILLS/hey-xray"
  ln -s ../../mine/hey-xray "$PROJECT/$CLAUDE_SKILLS/hey-xray"
  mod_session s2
  assert_links_to "$PROJECT/mine/hey-xray" "$PROJECT/$CLAUDE_SKILLS/hey-xray"
}

forged_sessions() {
  bashunit::data_set "../../pwned"
  bashunit::data_set "/pwned"
  bashunit::data_set "s1/../../pwned"
  bashunit::data_set "$(printf 'a%.0s' $(seq 1 200))"
}

# @data_provider forged_sessions
test_a_forged_session_writes_nothing_outside_dotheys_cache() {
  given session_started s1
  mod_beat "$1"
  assert_empty "$(find "$SCRATCH" -name pwned -print)"
}

# @data_provider forged_sessions
test_a_forged_session_never_makes_the_mod_active() {
  given session_started "$1"
  mod_beat "$1"
  assert_same "$(core_skills)" "$(core_links_in "$PROJECT/$CLAUDE_SKILLS")"
}
