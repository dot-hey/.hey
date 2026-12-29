# shellcheck shell=bash

hey::use framework.ui.screen framework.helpers.fs

# <command> run under <label> with a spinner turning beside it, its errors
# printed once it's done; the label alone in plain output. With
# UI_SPINNER_KEEP=false, the label goes too; UI_SPINNER_PLACE=before turns it
# before the label, a check there once it's done.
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
      if [ "$UI_SPINNER_PLACE" = before ]; then
        printf '\r%s %s' "$frame" "$text" >&2
      else
        printf '\r%s%s ' "${text:+$text }" "$frame" >&2
      fi
      drawn=true
    fi
    tick=$((tick + 1))
    sleep "$UI_SPINNER_INTERVAL"
  done
  wait "$process" || status=$?
  ! $drawn || printf '\r\033[K' >&2
  if [ "$UI_SPINNER_PLACE" = before ] && [ "$status" -eq 0 ]; then
    label="$(framework.console.output::paint "$UI_STYLE_SUCCESS" "$UI_ICON_SUCCESS") $label"
  fi
  [ -z "$label" ] || ! $UI_SPINNER_KEEP || framework.console.output::emit 2 "$label"
  framework.console.output::emit_file 2 "$errors"
  return "$status"
}
