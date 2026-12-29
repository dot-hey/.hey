# shellcheck shell=bash

# Claude Code's hook events, sent as it sends them to what setup registers,
# and what its answers say.

SETTINGS=".claude/settings.json"
HOOK_SESSION="s1"

# Gives the JSON <event> to what answers Claude Code's <name>, as hooks:run
# does; the answer is in OUTPUT. The commands registered, run whole, are tested
# in hooks, watch, and e2e/journeys.
hook() {
  printf '%s' "$2" > "$SCRATCH/event.json"
  INPUT="$SCRATCH/event.json" core 'paths::read_flags
    HARNESS_ONLY=claude
    hey::use core.harnesses.claude.hooks
    core.harnesses.claude.hooks::run "$1" "$(cat)"' "$1"
}

# The event of the call <id> to <tool> with the JSON <input>.
tool_event() {
  jq -nc --arg name "$1" --arg tool "$2" --argjson input "$3" --arg id "${4:-c1}" --arg cwd "$PROJECT" --arg session "$HOOK_SESSION" \
    '{session_id: $session, hook_event_name: $name, tool_name: $tool, tool_use_id: $id, cwd: $cwd, tool_input: $input}'
}

# The JSON object with each <key> <value> text.
object() {
  jq -nc '[$ARGS.positional | _nwise(2) | {(.[0]): .[1]}] | add' --args "$@"
}

tool_call() {
  hook PreToolUse "$(tool_event PreToolUse "$1" "$2")"
}

prompt_submit() {
  hook UserPromptSubmit "$(object hook_event_name UserPromptSubmit session_id "$HOOK_SESSION" prompt "$1")"
}

decision() { json '.hookSpecificOutput.permissionDecision?' "$OUTPUT"; }
context() { json '.hookSpecificOutput.additionalContext?' "$OUTPUT"; }
warning() { json '.systemMessage?' "$OUTPUT"; }

# The commands registered for <event> in the project's settings that run
# <what> of dotHey's.
registered() {
  json_in ".hooks.$1[]?.hooks[].command" "$PROJECT/$SETTINGS" | grep -F -- "${2:-hooks:run}" || true
}
