# shellcheck shell=bash

# The reply flags in a prompt, each turned into one directive line on the
# final reply, the message that ends the turn. A flag is a standalone word
# outside code: --short/--s, --verbose/--v, --vv, --vvv, --xray/--x, --chat.
# --short is the default, given on every prompt unless a verbose level is,
# and wins over one; the prompt's choice is kept for the reply check.

FLAGS_SHORT="- --short: your final reply, the message that ends your turn, is the bare minimum: the outcome and blockers, nothing else."
FLAGS_VERBOSE="- --verbose: your final reply, the message that ends your turn, has slightly more detail than the default, still concise."
FLAGS_VV="- --vv: your final reply, the message that ends your turn, explains the work: its reasons and key details, without filler."
FLAGS_VVV="- --vvv: your final reply, the message that ends your turn, holds the full detail of the work."
FLAGS_XRAY="- --xray: answer in an xray file (the hey-xray skill) instead of the chat, or move this chat into one."
FLAGS_CHAT="- --chat: bring the xray named into the chat, its open questions only."
FLAGS_CONFLICT="- conflict: --short and a verbose level were both given; --short applies."
FLAGS_VERBOSE_MARK=verbose

# The flags of <prompt>, outside code, once each, as " short verbose ... ".
core.guarantees.flags::given() {
  local text word flags=" "
  text=$(printf '%s\n' "$1" | awk '/^[[:space:]]*```/ { fenced = !fenced; next } !fenced' | sed 's/`[^`]*`//g')
  set -f
  for word in $text; do
    case "$word" in
      --s | --short) word=short ;;
      --v | --verbose) word=verbose ;;
      --vv) word=vv ;;
      --vvv) word=vvv ;;
      --x | --xray) word=xray ;;
      --chat) word=chat ;;
      *) continue ;;
    esac
    [[ "$flags" == *" $word "* ]] || flags="$flags$word "
  done
  set +f
  printf '%s\n' "$flags"
}

# The directive of the most verbose level in <flags>; nothing for none.
core.guarantees.flags::verbose_level() {
  case "$1" in
    *" vvv "*) printf '%s\n' "$FLAGS_VVV" ;;
    *" vv "*) printf '%s\n' "$FLAGS_VV" ;;
    *" verbose "*) printf '%s\n' "$FLAGS_VERBOSE" ;;
  esac
}

core.guarantees.flags::directives() {
  local flags lines="" verbose=false level
  flags=$(core.guarantees.flags::given "$1")
  level=$(core.guarantees.flags::verbose_level "$flags")
  if [ -n "$level" ] && [[ "$flags" == *" short "* ]]; then
    lines="$FLAGS_CONFLICT"$'\n'
    level=""
  fi
  [ -z "$level" ] || verbose=true
  lines="$lines${level:-$FLAGS_SHORT}"$'\n'
  [[ "$flags" != *" xray "* ]] || lines="$lines$FLAGS_XRAY"$'\n'
  [[ "$flags" != *" chat "* ]] || lines="$lines$FLAGS_CHAT"$'\n'
  core.guarantees.flags::remember "$verbose"
  printf 'dotHey reply flags in this prompt:\n%s' "$lines"
}

# Keeps for the reply check whether this prompt asked for --verbose.
core.guarantees.flags::remember() {
  local mark
  mark=$(core.guarantees.dispatch::mark "$FLAGS_VERBOSE_MARK") || return 0
  if $1; then
    : > "$mark" 2>/dev/null || true
  else
    rm -f -- "$mark"
  fi
}

# Whether the prompt this reply answers asked for --verbose.
core.guarantees.flags::verbose() {
  local mark
  mark=$(core.guarantees.dispatch::mark "$FLAGS_VERBOSE_MARK") && [ -f "$mark" ]
}
