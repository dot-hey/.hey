# shellcheck shell=bash

DESCRIPTION="Show dotHey's event declarations: core's and each plugin's events.json."
HIDDEN=true
JSON=true

hey::use framework.console.output framework.helpers.json framework.ui.theme

usage() {
  cat <<EOF2
Prints the event declarations dotHey's interfaces follow: which activity
becomes a dotHey event, how each is shown, and which stage it moves. They come
from $(hey::relative "$CORE_DIR")/events.json and each installed plugin's
events.json, core first. For dotHey's interfaces (the Claude Code mod); not
listed.

Usage:
  bash hey events:rules [--json]

Options:
  --json       Print {"core": {...}, "plugins": [{"plugin", "events"}],
               "spinner": {"frames": [...], "ms"}}; "spinner" is dotHey's, each
               frame shown for "ms" milliseconds.
  -h, --help   Show this help.

Notes:
  - A plugin's events.json that isn't valid JSON is left out, with a warning.
EOF2
}

# The theme's spinner, as JSON.
spinner() {
  local frame frames=""
  for frame in "${UI_SPINNER_FRAMES[@]}"; do
    frames="$frames${frames:+,}$(framework.helpers.json::string "$frame")"
  done
  printf '{"frames":[%s],"ms":%s}' "$frames" "$((UI_SPINNER_REDRAW_MS * UI_SPINNER_HOLD))"
}

handle() {
  local core plugin file document plugins=""
  [ $# -eq 0 ] || framework.console.output::fail_as "$EXIT_USAGE" "events:rules takes no arguments."
  core=$(framework.helpers.json::encoded "$(cat -- "$CORE_DIR/events.json" 2>/dev/null)" .)
  [ -n "$core" ] || framework.console.output::fail "dotHey's $(hey::relative "$CORE_DIR")/events.json can't be read."
  while IFS= read -r plugin; do
    file="$plugin/events.json"
    plugin="${plugin#"$PLUGINS_DIR"/}"
    [ -f "$file" ] || continue
    document=$(framework.helpers.json::encoded "$(cat -- "$file")" .)
    if [ -z "$document" ]; then
      framework.console.output::warn "Left out $(hey::relative "$file"): it isn't valid JSON." >&2
      continue
    fi
    plugins="$plugins${plugins:+,}{\"plugin\":$(framework.helpers.json::string "$plugin"),\"events\":$document}"
  done < <(paths::plugins)
  if $HEY_JSON; then
    printf '{"core":%s,"plugins":[%s],"spinner":%s}\n' "$core" "$plugins" "$(spinner)"
  else
    framework.helpers.json::keys "$core" .events
  fi
}
