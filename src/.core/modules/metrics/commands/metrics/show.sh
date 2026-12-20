# shellcheck shell=bash

DESCRIPTION="Show what a recorded session took and cost."
DOCS="concepts/guarantees"
JSON=true

hey::use framework.console.args framework.console.output framework.helpers.json core.modules.metrics.service core.modules.metrics.report framework.helpers.fs

usage() {
  cat <<EOF2
Shows the numbers of a session stored in the activity log: its turns, time,
cost and tokens, its tools and permissions, and dotHey's part in it.

Usage:
  bash hey metrics:show [<session>] [--json]

Arguments:
  <session>    The session's id (default: the latest one stored).

Options:
  --json       Print {"session", "harness", "turns", "durationMs", "cost":
               {"usd"}, "tokens": {"read", "written", "new", "output"},
               "tools", "permissions": {"asked", "allowed"}, "features",
               "skills", "refusals", "reminders", "addedMs", "overlaps",
               "missing"}; what the log doesn't have is null.
  -h, --help   Show this help.

Examples:
  bash hey metrics:show
  bash hey metrics:show --json

Notes:
  - Sessions are stored while metrics.log is on, after bash hey link.
  - The cost is Claude Code's own estimate, not a bill.
  - Overlapping instructions are named for you to compare, never judged.
EOF2
}

# What <path> gives in the document, as text that's safe to print.
text() {
  framework.helpers.json::values "$REPORT" "$1" | LC_ALL=C tr -d '\000-\011\013-\037\177'
}

# <milliseconds> in words, e.g. 1 min 52 s.
duration() {
  awk -v ms="$1" 'BEGIN {
    if (ms < 1000) { printf "%d ms", ms; exit }
    s = int(ms / 1000 + 0.5); h = int(s / 3600); m = int(s % 3600 / 60); s = s % 60
    if (h) printf "%d h %d min", h, m; else if (m) printf "%d min %d s", m, s; else printf "%d s", s
  }'
}

money() {
  awk -v usd="$1" 'BEGIN { printf "%.2f USD", usd }'
}

row() {
  framework.console.output::line "  $(printf '%-13s' "$1") $2"
}

# A title and the <rows> under it, when there are any.
section() {
  local line
  [ -n "$2" ] || return 0
  framework.console.output::newline
  framework.console.output::title "$1"
  while IFS= read -r line; do
    framework.console.output::line "$line"
  done < <(printf '%s\n' "$2" | LC_ALL=C tr -d '\000-\011\013-\037\177')
}

# The lists of the document as rows: each <path>'s values in turn, put in <format>.
rows() {
  local list="$1" format="$2" path columns=() index=0
  shift 2
  [ -n "$(framework.helpers.json::encoded "$REPORT" ".${list}[]")" ] || return 0
  for path in "$@"; do
    framework.helpers.json::encoded "$REPORT" ".${list}[].$path" > "$WORK/$index"
    columns+=("$WORK/$index")
    index=$((index + 1))
  done
  paste "${columns[@]}" | awk -F '\t' -v format="$format" '
    function plain(value) { if (value ~ /^"/) { value = substr(value, 2, length(value) - 2); gsub(/\\u[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]/, "", value); gsub(/\\"/, "\"", value); gsub(/\\[nrtbf]/, " ", value) } return value }
    { printf format "\n", plain($1), plain($2), plain($3), plain($4) }'
}

print_page() {
  local value
  framework.console.output::title "Session $(text .session)"
  row Turns "$(text .turns)$(value=$(text .durationMs); [ -z "$value" ] || printf ' · %s' "$(duration "$value")")"
  value=$(text .cost.usd)
  [ -z "$value" ] || row Cost "$(money "$value")"
  value=$(text .tokens.read)
  [ -z "$value" ] || row Tokens "$value from the cache · $(text .tokens.written) written to it · $(text .tokens.new) new · $(text .tokens.output) written by the model"
  row Permissions "$(text .permissions.asked) asked · $(text .permissions.allowed) allowed"
  value=$(text .addedMs)
  [ -z "$value" ] || row "Hooks" "$(duration "$value") waiting on the events dotHey answers"
  value=$(text .reminders)
  [ -z "$value" ] || row Reminders "$value"
  section Tools "$(rows tools '  %-13s %d calls · %d failed · %d ms' name calls failed durationMs)"
  section Features "$(rows features '  %s %s · %d ms · %.2f USD' feature stage durationMs usd)"
  section Skills "$(rows skills '  %s · %d characters · loads: %d' name characters loads)"
  section "Guards that refused" "$(rows refusals '  %s · %d' code count)"
  section "Harness instructions to compare with dotHey's" "$(text '.overlaps[]' | sed 's/^/  /')"
  section "Not in the log" "$(text '.missing[]' | while IFS= read -r value; do
    case "$value" in
      end) printf "  The session's end: it's still going, or was cut.\n" ;;
      lines) printf '  Some lines, cut short or unreadable.\n' ;;
      *) printf '  %s\n' "$value" ;;
    esac
  done)"
}

handle() {
  local session="" directory
  while [ $# -gt 0 ]; do
    case "$1" in
      -*) framework.console.args::unexpected "$1" ;;
      *)
        [ -z "$session" ] || framework.console.args::unexpected "$1"
        session="$1"
        [[ "$session" =~ $METRICS_SESSION_PATTERN ]] || framework.console.args::invalid "A session's id has only letters, numbers, - and _."
        ;;
    esac
    shift
  done
  core.modules.metrics.service::directory > /dev/null || { hey::flush_errors; return "$EXIT_FAILURE"; }
  if ! directory=$(core.modules.metrics.report::find "$session"); then
    [ -z "$session" ] || framework.console.output::fail_as "$EXIT_NOT_FOUND" "The session $session isn't stored in the activity log." "To show the latest one, run: bash hey metrics:show"
    if core.modules.metrics.service::is_on; then
      framework.console.output::fail_as "$EXIT_PRECONDITION" "No session is stored yet." "Run bash hey link, then start a new session."
    fi
    framework.console.output::fail_as "$EXIT_PRECONDITION" "No session is stored, as the activity log is off." \
      "To turn it on, set \"metrics\": {\"log\": true} in $(hey::relative "$SETTINGS_FILE"), then run bash hey link."
  fi
  REPORT=$(core.modules.metrics.report::document "$directory")
  if $HEY_JSON; then
    printf '%s\n' "$REPORT"
    return 0
  fi
  framework.helpers.fs::make_temp_dir WORK || framework.console.output::fail "Couldn't create a temporary directory; please check free space and \$TMPDIR."
  print_page
}
