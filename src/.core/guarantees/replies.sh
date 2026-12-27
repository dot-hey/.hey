# shellcheck shell=bash

# The reply check: filler REPLIES.md leaves out, at a reply's start or end,
# recorded when the turn stops and told to the model with the user's next
# message, once. It never continues a turn.

hey::use core.guarantees.codes core.guarantees.flags

# Filler, matched in lowercase, outside code: openers at the reply's start,
# closers anywhere.
REPLIES_OPENERS='^(great question|certainly[!,.]|sure[!,.]|absolutely[!,.]|of course[!,.])'
REPLIES_CLOSERS='(let me know if|hope this helps|feel free to (ask|reach out|let me know)|happy to help|is there anything else|(just )?say the word)'

# Records the filler in GUARANTEE_REPLY, if any.
# A report's lines: a label of one word, and at most this many characters
# after it or after the line's icon.
REPLIES_REPORT_WIDTH=60
REPLIES_REPORT='^(✅|⚠|❌)'
REPLIES_LABEL='^[A-Za-z][A-Za-z0-9-]*$'

# The first line of the report <text> past the limits, with what's wrong with
# it ("long", "label", or "after": text past the report, unless <verbose> is
# true); nothing when every line keeps to them, or it's no report. Characters
# are counted, not bytes.
core.guarantees.replies::report_fault() {
  local verbose="${2:-false}" line label rest started=false
  [[ "$(printf '%s\n' "$1" | sed -n '/[^[:space:]]/{p;q;}')" =~ $REPLIES_REPORT ]] || return 0
  [[ "$(printf '%s\n' "$1" | sed -n '/[^[:space:]]/{p;q;}')" != ✅✅* ]] || return 0
  while IFS= read -r line; do
    rest=""
    case "$line" in
      "- "*:*)
        label="${line#- }"
        label="${label%%:*}"
        label="${label//\*/}"
        rest="${line#*:}"
        [[ "$label" =~ $REPLIES_LABEL ]] || { printf 'label\t%s\n' "$line"; return 0; }
        ;;
      ⚠* | ❌* | 🔷*) rest="${line#* }" ;;
      *)
        core.guarantees.replies::is_text_after "$line" "$started" "$verbose" && { printf 'after\t%s\n' "$line"; return 0; }
        started=true
        continue
        ;;
    esac
    rest="${rest# }"
    [ "$(printf '%s' "$rest" | LC_ALL=C tr -d '\200-\277' | wc -c)" -le "$REPLIES_REPORT_WIDTH" ] || { printf 'long\t%s\n' "$line"; return 0; }
  done < <(printf '%s\n' "$1" | awk '/^[[:space:]]*```/ { fenced = !fenced; next } !fenced')
}

# Whether <line> is text past the report: not blank, once the report has
# <started>, and not asked for with --verbose.
core.guarantees.replies::is_text_after() {
  $2 && ! $3 || return 1
  [ -n "${1//[[:space:]]/}" ]
}

core.guarantees.replies::check() {
  local text mark phrase="" verbose
  ! $GUARANTEE_CONTINUED && [ "$GUARANTEE_REPLIES_STYLE" != other ] || return 0
  mark=$(core.guarantees.dispatch::mark replies) || return 0
  text=$(printf '%s\n' "$GUARANTEE_REPLY" | awk '/^[[:space:]]*```/ { fenced = !fenced; next } !fenced' | sed 's/`[^`]*`//g' | tr '[:upper:]' '[:lower:]')
  if [[ "$(printf '%s' "$text" | sed -n '/[^[:space:]]/{p;q;}' | sed 's/^[[:space:]]*//')" =~ $REPLIES_OPENERS ]]; then
    phrase="${BASH_REMATCH[1]}"
  elif [[ "$(printf '%s' "$text" | tr '\n' ' ')" =~ $REPLIES_CLOSERS ]]; then
    phrase="${BASH_REMATCH[1]}"
  fi
  if [ -n "$phrase" ]; then
    printf 'HEY-R-FILLER\t%s\n' "$phrase" > "$mark" 2>/dev/null || true
    return 0
  fi
  verbose=false
  ! core.guarantees.flags::verbose || verbose=true
  phrase=$(core.guarantees.replies::report_fault "$GUARANTEE_REPLY" "$verbose")
  [ -z "$phrase" ] || printf 'HEY-R-REPORT\t%s\n' "${phrase#*$'\t'}" > "$mark" 2>/dev/null || true
}

# The finding recorded for this session, as one line, then forgotten.
core.guarantees.replies::pending() {
  local mark phrase
  mark=$(core.guarantees.dispatch::mark replies) && [ -f "$mark" ] || return 0
  phrase=$(head -n 1 -- "$mark")
  rm -f -- "$mark"
  case "$phrase" in HEY-R-*$'\t'*) ;; *) phrase="HEY-R-FILLER"$'\t'"$phrase" ;; esac
  printf '%s (your last reply had "%s")\n' "$(core.guarantees.codes::line "${phrase%%$'\t'*}")" "${phrase#*$'\t'}"
}
