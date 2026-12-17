# shellcheck shell=bash
# Shared by f004's tests: Claude Code hook events sent to bash hey hooks:run.

. "$(dirname -- "${BASH_SOURCE[0]}")/../f001--install-plug-and-play/helpers.sh"

SETTINGS=".claude/settings.json"

# Sends <json> as Claude Code's <event> payload; the answer in HOOK.
hook() {
  printf '%s' "$2" > "$SANDBOX/.hook-input"
  run bash -c "bash ./hey hooks:run $1 --harness claude < .hook-input"
  HOOK="$OUTPUT"
}

# A tool call of <tool> with the JSON <input>.
tool_call() {
  hook PreToolUse "{\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"$1\",\"tool_input\":$2}"
  assert_success "hooks:run never fails the harness"
}

# A Bash call running <command> (a JSON string's content).
shell_call() {
  tool_call Bash "{\"command\":\"$1\"}"
}

# Every part of <event>'s answer, as the harness runs one hook per part: the
# contexts joined in HOOK_CONTEXT, the warnings of the first part kept.
all_parts() {
  local part joined="" first=""
  for part in 1 2 3 4; do
    printf '%s' "$2" > "$SANDBOX/.hook-input"
    run bash -c "bash ./hey hooks:run $1 --harness claude --part $part < .hook-input"
    assert_success
    [ "$part" -gt 1 ] || first="$OUTPUT"
    HOOK="$OUTPUT"
    joined="$joined$(context)"$'\n'
  done
  HOOK="$first"
  HOOK_CONTEXT="$joined"
}

session_start() {
  all_parts SessionStart "{\"hook_event_name\":\"SessionStart\",\"source\":\"${1:-startup}\"}"
}

prompt_submit() {
  hook UserPromptSubmit "{\"hook_event_name\":\"UserPromptSubmit\",\"prompt\":\"$1\"}"
  assert_success
}

decision() { json_value "$HOOK" '.hookSpecificOutput.permissionDecision'; }
context() { json_value "$HOOK" '.hookSpecificOutput.additionalContext'; }
block() { printf '%s' "$HOOK_CONTEXT"; }
warning() { json_value "$HOOK" '.systemMessage'; }

assert_denied() {
  assert_equal "$(decision)" "deny"
}

assert_allowed() {
  assert_equal "$(decision)" ""
}

# The commands dotHey registered for <event> in the settings file.
registered() {
  json_value "$(cat "$SANDBOX/$SETTINGS")" ".hooks.$1[].hooks[].command" | grep -F 'hooks:run' || true
}

# A top-level context file <name> with frontmatter lines <front> and <body>.
context_file() {
  printf -- '---\nname: %s\n%b\n---\n\n%s\n' "$1" "$2" "$3" > "$DOTHEY/$1"
}
