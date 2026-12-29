# shellcheck shell=bash

hey::use framework.ui.screen framework.helpers.fs

# <command> run under <label> with a spinner before it, a check in its place
# once it's done, then the command's errors; the label alone in plain output.
# With UI_SPINNER_KEEP=false, the label goes too.
framework.ui.spinner::run() {
  local label="$1" text frame errors status=0 process tick=0 drawn=false count=${#UI_SPINNER_FRAMES[@]}
  shift
  framework.helpers.fs::make_temp_file errors || return 1
  if ! framework.ui.screen::is_rich; then
    [ -z "$label" ] || ! $UI_SPINNER_KEEP || framework.console.output::emit 2 "$label"
    "$@" 2>"$errors" || status=$?
    framework.console.output::emit_file 2 "$errors"
    return "$status"
  fi
  text=$(framework.console.output::render 2 "$label")
  "$@" 2>"$errors" &
  process=$!
  while kill -0 "$process" 2>/dev/null; do
    if [ "$tick" -ge "$UI_SPINNER_GRACE_FRAMES" ] || [ -n "$label" ]; then
      frame="${UI_SPINNER_FRAMES[$((tick / UI_SPINNER_HOLD % count))]}"
      printf '\r%s %s' "$frame" "$text" >&2
      drawn=true
    fi
    tick=$((tick + 1))
    sleep "$UI_SPINNER_INTERVAL"
  done
  wait "$process" || status=$?
  ! $drawn || printf '\r\033[K' >&2
  if [ -n "$label" ] && [ "$status" -eq 0 ]; then
    label="$(framework.console.output::paint "$UI_STYLE_SUCCESS" "$UI_ICON_SUCCESS") $label"
  fi
  [ -z "$label" ] || ! $UI_SPINNER_KEEP || framework.console.output::emit 2 "$label"
  framework.console.output::emit_file 2 "$errors"
  return "$status"
}
