# shellcheck shell=bash

# Claude Code's side of dotHey's guarantees: its hook events in, its hook
# answers out. What is guaranteed lives in core.guarantees, which never names
# a harness. https://code.claude.com/docs/en/hooks

# Claude Code caps each hook's additionalContext at 10,000 characters; bytes
# are counted here, which is stricter, with room for its own wrapping. A long
# answer comes in parts, one per hook (harness.json .hooks.parts).
CLAUDE_HOOK_CAP=9600

hey::use framework.helpers.json framework.helpers.frontmatter core.harnesses.harness core.guarantees.dispatch

core.harnesses.claude.hooks::run() {
  local event="$1" input="$2" part="${3:-1}" neutral settings parts
  case "$event" in
    SessionStart) neutral=session ;;
    UserPromptSubmit) neutral=prompt ;;
    PreToolUse) neutral=tool ;;
    SubagentStart) neutral=agent ;;
    Stop) neutral=stop ;;
    *) return 0 ;;
  esac
  core.guarantees.dispatch::reset
  settings=$(core.harnesses.harness::data claude .hooks.file)
  GUARANTEE_SETTINGS_FILE="$BASE/$settings"
  parts=$(core.harnesses.harness::data claude ".hooks.parts.$event")
  [[ "$parts" =~ ^[1-9][0-9]*$ ]] || parts=1
  [ "$part" -le "$parts" ] || return 0
  GUARANTEE_CAPACITY=$((CLAUDE_HOOK_CAP * parts * 9 / 10))
  if [ -z "$(framework.helpers.json::encoded "$input" .)" ]; then
    GUARANTEE_UNREADABLE=true
  else
    GUARANTEE_SESSION=$(framework.helpers.json::values "$input" .session_id)
    GUARANTEE_PROMPT=$(framework.helpers.json::values "$input" .prompt)
    GUARANTEE_REPLY=$(framework.helpers.json::values "$input" .last_assistant_message)
    [ "$(framework.helpers.json::values "$input" .stop_hook_active)" != true ] || GUARANTEE_CONTINUED=true
    GUARANTEE_TOOL=$(framework.helpers.json::values "$input" .tool_name)
    GUARANTEE_COMMAND=$(framework.helpers.json::values "$input" .tool_input.command)
    GUARANTEE_PATHS=$(
      framework.helpers.json::values "$input" .tool_input.file_path
      framework.helpers.json::values "$input" .tool_input.notebook_path
      framework.helpers.json::values "$input" .tool_input.path
    )
    GUARANTEE_URL=$(framework.helpers.json::values "$input" .tool_input.url)
    GUARANTEE_CONTENT=$(framework.helpers.json::values "$input" .tool_input.content)
    GUARANTEE_OLD=$(framework.helpers.json::values "$input" .tool_input.old_string)
    GUARANTEE_NEW=$(framework.helpers.json::values "$input" .tool_input.new_string)
  fi
  core.harnesses.claude.hooks::style
  core.guarantees.dispatch::run "$neutral"
  if [ "$parts" -gt 1 ]; then
    GUARANTEE_CONTEXT=$(core.harnesses.claude.hooks::part "$GUARANTEE_CONTEXT" "$part")
    [ "$part" -eq 1 ] || GUARANTEE_WARNINGS=()
  fi
  core.harnesses.claude.hooks::answer "$event"
}

# The output style the project's settings select, into GUARANTEE_REPLIES_STYLE:
# dothey (dotHey's), other (any other, default included, which turns dotHey's
# reply format off), or empty when none does. The first of
# .hooks.styleSettings[] that sets outputStyle decides.
core.harnesses.claude.hooks::style() {
  local path document style
  while IFS= read -r path; do
    document=$(cat -- "$BASE/$path" 2>/dev/null) || continue
    style=$(framework.helpers.json::values "$document" .outputStyle)
    [ -n "$style" ] || continue
    GUARANTEE_REPLIES_STYLE=other
    [ "$style" != "$(framework.helpers.frontmatter::field "$CORE_DIR/REPLIES.md" name)" ] || GUARANTEE_REPLIES_STYLE=dothey
    return 0
  done < <(core.harnesses.harness::data claude '.hooks.styleSettings[]')
}

# Part <n> of <text>, cut at line ends into pieces that fit the cap; nothing
# past the last piece.
core.harnesses.claude.hooks::part() {
  printf '%s\n' "$1" | LC_ALL=C awk -v cap="$CLAUDE_HOOK_CAP" -v wanted="$2" '
    BEGIN { part = 1; size = 0 }
    {
      line = $0 "\n"
      if (size > 0 && size + length(line) > cap) { part++; size = 0 }
      size += length(line)
      if (part != wanted) next
      if (!started && wanted > 1) printf "# dotHey session context (continued, part %d)\n\n", wanted
      started = 1
      printf "%s", line
    }
  '
}

# The hook's JSON answer: a refusal, or context for Claude, and the warnings
# for the person; nothing when there's nothing to say.
core.harnesses.claude.hooks::answer() {
  local event="$1" specific="" message=""
  if [ -n "$GUARANTEE_DENY" ]; then
    specific="\"permissionDecision\":\"deny\",\"permissionDecisionReason\":$(framework.helpers.json::string "$GUARANTEE_DENY")"
  elif [ -n "$GUARANTEE_CONTEXT" ]; then
    specific="\"additionalContext\":$(framework.helpers.json::string "$GUARANTEE_CONTEXT")"
  fi
  [ ${#GUARANTEE_WARNINGS[@]} -eq 0 ] || message=$(printf '%s\n' "${GUARANTEE_WARNINGS[@]}")
  [ -n "$specific$message" ] || return 0
  printf '{'
  [ -z "$specific" ] || printf '"hookSpecificOutput":{"hookEventName":"%s",%s}' "$event" "$specific"
  [ -z "$message" ] || printf '%s"systemMessage":%s' "${specific:+,}" "$(framework.helpers.json::string "${message%$'\n'}")"
  printf '}\n'
}
