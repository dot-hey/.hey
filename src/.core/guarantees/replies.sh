# shellcheck shell=bash

# The reply check: filler REPLIES.md leaves out, at a reply's start or end,
# recorded when the turn stops and told to the model with the user's next
# message, once. It never continues a turn.

hey::use core.guarantees.codes

# Filler, matched in lowercase, outside code: openers at the reply's start,
# closers anywhere.
REPLIES_OPENERS='^(great question|certainly[!,.]|sure[!,.]|absolutely[!,.]|of course[!,.])'
REPLIES_CLOSERS='(let me know if|hope this helps|feel free to (ask|reach out|let me know)|happy to help|is there anything else|(just )?say the word)'

# Records the filler in GUARANTEE_REPLY, if any.
core.guarantees.replies::check() {
  local text mark phrase=""
  ! $GUARANTEE_CONTINUED && [ "$GUARANTEE_REPLIES_STYLE" != other ] || return 0
  mark=$(core.guarantees.dispatch::mark replies) || return 0
  text=$(printf '%s\n' "$GUARANTEE_REPLY" | awk '/^[[:space:]]*```/ { fenced = !fenced; next } !fenced' | sed 's/`[^`]*`//g' | tr '[:upper:]' '[:lower:]')
  if [[ "$(printf '%s' "$text" | sed -n '/[^[:space:]]/{p;q;}' | sed 's/^[[:space:]]*//')" =~ $REPLIES_OPENERS ]]; then
    phrase="${BASH_REMATCH[1]}"
  elif [[ "$(printf '%s' "$text" | tr '\n' ' ')" =~ $REPLIES_CLOSERS ]]; then
    phrase="${BASH_REMATCH[1]}"
  fi
  [ -n "$phrase" ] || return 0
  printf '%s\n' "$phrase" > "$mark" 2>/dev/null || true
}

# The finding recorded for this session, as one line, then forgotten.
core.guarantees.replies::pending() {
  local mark phrase
  mark=$(core.guarantees.dispatch::mark replies) && [ -f "$mark" ] || return 0
  phrase=$(head -n 1 -- "$mark")
  rm -f -- "$mark"
  printf '%s (your last reply had "%s")\n' "$(core.guarantees.codes::line HEY-R-FILLER)" "$phrase"
}
