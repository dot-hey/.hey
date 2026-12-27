# shellcheck shell=bash

# Claude Code's side of dotHey's guarantees: its hook events in, its hook
# answers out. What is guaranteed lives in core.guarantees, which never names
# a harness. https://code.claude.com/docs/en/hooks

# Claude Code caps each hook's additionalContext at 10,000 characters; bytes
# are counted here, which is stricter, with room for its own wrapping. A long
# answer comes in parts, one per hook (harness.json .hooks.parts; UNUSED
# (d004) while every event has one).
CLAUDE_HOOK_CAP=9600
# What's read of an event, in the order run takes them.
CLAUDE_HOOK_FIELDS=(.session_id .prompt .last_assistant_message .stop_hook_active .tool_name
  .tool_input.command .tool_input.file_path .tool_input.notebook_path .tool_input.path .tool_input.url .tool_input.content
  .tool_use_id .cwd .tool_input.run_in_background .background_tasks)

hey::use framework.helpers.json framework.helpers.text framework.helpers.frontmatter core.harnesses.harness core.guarantees.dispatch

core.harnesses.claude.hooks::run() {
  local event="$1" input="$2" part="${3:-1}" neutral parts fields=()
  case "$event" in
    SessionStart) neutral=session ;;
    UserPromptSubmit) neutral=prompt ;;
    PreToolUse) neutral=tool ;;
    PostToolUse | PostToolUseFailure) neutral=after ;;
    SubagentStart) neutral=agent ;;
    ConfigChange) neutral=settings ;;
    Stop) neutral=stop ;;
    # Sent by dotHey's mod once it loads, not by Claude Code (f013)
    ModStart) neutral=mod ;;
    *) return 0 ;;
  esac
  core.guarantees.dispatch::reset
  GUARANTEE_HARNESS=claude
  GUARANTEE_SETTINGS_FILES=$(core.harnesses.harness::data claude '.hooks.styleSettings[]' | sed "s|^|$(framework.helpers.text::escape_replacement "$BASE/")|")
  parts=$(core.harnesses.harness::data claude ".hooks.parts.$event")
  [[ "$parts" =~ ^[1-9][0-9]*$ ]] || parts=1
  [ "$part" -le "$parts" ] || return 0
  GUARANTEE_CAPACITY=$((CLAUDE_HOOK_CAP * parts * 9 / 10))
  if ! framework.helpers.json::values_to fields "$input" "${CLAUDE_HOOK_FIELDS[@]}"; then
    GUARANTEE_UNREADABLE=true
  else
    GUARANTEE_SESSION="${fields[0]}"
    GUARANTEE_PROMPT="${fields[1]}"
    GUARANTEE_REPLY="${fields[2]}"
    [ "${fields[3]}" != true ] || GUARANTEE_CONTINUED=true
    GUARANTEE_TOOL="${fields[4]}"
    GUARANTEE_COMMAND="${fields[5]}"
    GUARANTEE_PATHS=$(printf '%s\n' "${fields[@]:6:3}")
    GUARANTEE_URL="${fields[9]}"
    GUARANTEE_CONTENT="${fields[10]}"
    GUARANTEE_CALL="${fields[11]}"
    GUARANTEE_DIRECTORY="${fields[12]}"
    [ "${fields[13]}" != true ] && [ "$GUARANTEE_TOOL" != Monitor ] || GUARANTEE_BACKGROUND=true
    # Only a turn's end says what still runs in the background
    case "$neutral:${fields[14]}" in stop: | "stop:[]") GUARANTEE_RUNNING=false ;; esac
    [ "$neutral" != tool ] || core.harnesses.claude.hooks::call "$input"
  fi
  # Only these answer by the reply format
  case "$neutral" in session | agent | prompt | stop) core.harnesses.claude.hooks::style ;; esac
  core.guarantees.dispatch::run "$neutral"
  [ "$neutral" != session ] || core.harnesses.claude.hooks::check_log
  if [ "$parts" -gt 1 ]; then
    GUARANTEE_CONTEXT=$(core.harnesses.claude.hooks::part "$GUARANTEE_CONTEXT" "$part")
    [ "$part" -eq 1 ] || GUARANTEE_WARNINGS=()
  fi
  core.harnesses.claude.hooks::answer "$event"
}

# Warns the person when the activity log is on and nothing records: link
# registers its hooks, and didn't run since.
core.harnesses.claude.hooks::check_log() {
  local path
  hey::use core.harnesses.capabilities.hooks
  core.harnesses.capabilities.hooks::is_recording || return 0
  path=$(core.harnesses.capabilities.hooks::file claude) || return 0
  ! grep -qF -- "$HOOKS_RECORD_MARK" "$path" 2>/dev/null || return 0
  GUARANTEE_WARNINGS+=("dotHey's activity log is on, but its hooks aren't registered, so part of the session isn't stored. Please run: bash hey link")
}

# What the guards and the watch need to know of a call about to run: its edits,
# and whether its effects can be told beforehand (the tools in
# .hooks.unwatched[] do only what their fields say).
core.harnesses.claude.hooks::call() {
  local input="$1" edits edit
  core.harnesses.harness::data claude '.hooks.unwatched[]' | grep -xF -- "$GUARANTEE_TOOL" >/dev/null || GUARANTEE_WATCHED=true
  case "$GUARANTEE_TOOL" in
    Edit) edits=$(framework.helpers.json::encoded "$input" .tool_input) ;;
    MultiEdit) edits=$(framework.helpers.json::encoded "$input" '.tool_input.edits[]') ;;
    *) return 0 ;;
  esac
  while IFS= read -r edit; do
    [ -n "$edit" ] || continue
    GUARANTEE_OLD+=("$(framework.helpers.json::values "$edit" .old_string)")
    GUARANTEE_NEW+=("$(framework.helpers.json::values "$edit" .new_string)")
    GUARANTEE_ALL+=("$(framework.helpers.json::values "$edit" .replace_all)")
  done <<< "$edits"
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

# UNUSED (d004): harness.json sets one part per event, as the session context
# (DOTHEY.md and paths) fits one hook's cap; kept for a context that outgrows it.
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
  # Settings put back: the change that was wrong isn't applied
  if [ "$event" = ConfigChange ]; then
    [ -z "$GUARANTEE_NOTICE" ] || printf '{"decision":"block","reason":%s}\n' "$(framework.helpers.json::string "$GUARANTEE_NOTICE")"
    return 0
  fi
  [ ${#GUARANTEE_WARNINGS[@]} -eq 0 ] || message=$(printf '%s\n' "${GUARANTEE_WARNINGS[@]}")
  [ -n "$specific$message" ] || return 0
  printf '{'
  [ -z "$specific" ] || printf '"hookSpecificOutput":{"hookEventName":"%s",%s}' "$event" "$specific"
  [ -z "$message" ] || printf '%s"systemMessage":%s' "${specific:+,}" "$(framework.helpers.json::string "${message%$'\n'}")"
  printf '}\n'
}
