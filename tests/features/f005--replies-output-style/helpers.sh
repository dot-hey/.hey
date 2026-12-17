# shellcheck shell=bash
# Shared by f005's tests.

. "$(dirname -- "${BASH_SOURCE[0]}")/../f004--guarantees-dispatcher/helpers.sh"

# A reply's end: Claude Code's Stop payload, <text> as a JSON string's content.
stop_with() {
  hook Stop "{\"hook_event_name\":\"Stop\",\"session_id\":\"${2:-s-$$}\",\"stop_hook_active\":${3:-false},\"last_assistant_message\":\"$1\"}"
  assert_success
}

# The user's next message in the same session.
next_prompt() {
  hook UserPromptSubmit "{\"hook_event_name\":\"UserPromptSubmit\",\"session_id\":\"${1:-s-$$}\",\"prompt\":\"go on\"}"
  assert_success
}

# Selects <style> in the project's <file> (settings.json or settings.local.json).
style_in() {
  mkdir -p "$SANDBOX/.claude"
  printf '{"outputStyle": "%s"}\n' "$2" > "$SANDBOX/.claude/$1"
}

reply_lines() { block | grep -c '✅ <outcome' || true; }
