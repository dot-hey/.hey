# shellcheck shell=bash

# The reply flags in a prompt, each turned into one directive line. A flag is
# a standalone word outside code: --short/--s, --expand/--e, --xray/--x,
# --chat. --short wins over --expand.

core.guarantees.flags::directives() {
  local text word flags=" " lines=""
  text=$(printf '%s\n' "$1" | awk '/^[[:space:]]*```/ { fenced = !fenced; next } !fenced' | sed 's/`[^`]*`//g')
  set -f
  for word in $text; do
    case "$word" in
      --s | --short) word=short ;;
      --e | --expand) word="expand" ;;
      --x | --xray) word=xray ;;
      --chat) word=chat ;;
      *) continue ;;
    esac
    [[ "$flags" == *" $word "* ]] || flags="$flags$word "
  done
  set +f
  [ "$flags" != " " ] || return 0
  [[ "$flags" == *" short "* ]] && [[ "$flags" == *" expand "* ]] \
    && flags="${flags/ expand / }" lines="- conflict: --short and --expand were both given; --short applies."$'\n'
  for word in $flags; do
    case "$word" in
      short) lines="$lines- --short: reply with the bare minimum, the outcome and blockers, nothing else."$'\n' ;;
      expand) lines="$lines- --expand: reply with slightly more detail than the default, still concise."$'\n' ;;
      xray) lines="$lines- --xray: answer in an xray file (the hey-xray skill) instead of the chat, or move this chat into one."$'\n' ;;
      chat) lines="$lines- --chat: bring the xray named into the chat, its open questions only."$'\n' ;;
    esac
  done
  printf 'dotHey reply flags in this prompt:\n%s' "$lines"
}
