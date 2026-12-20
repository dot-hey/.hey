# shellcheck shell=bash

DESCRIPTION="Emit a dotHey event, for dotHey's interfaces and listeners (e.g. a stage started)."
HIDDEN=true
FOR_AGENTS=true

hey::use framework.console.output framework.helpers.json

usage() {
  cat <<EOF2
Emits <name>, an event dotHey's events.json (or a plugin's) declares, with its
payload as <key>=<value> pairs, where the fact happens: dotHey's interfaces
and listeners act on it. It prints the event (its envelope and payload) as
JSON and changes nothing. Not listed.

Usage:
  bash hey events:emit <name> [<key>=<value>...]

Arguments:
  <name>          An event's name, such as hey.work.stage.started.
  <key>=<value>   The payload, such as stage=coding; quote a value with spaces.

Options:
  -h, --help   Show this help.

Examples:
  bash hey events:emit hey.work.stage.started stage=coding
  bash hey events:emit hey.work.note.added text="Waiting for review"
EOF2
}

# Whether <name> is declared by <keys> (one per line), * standing for one
# segment.
declared() {
  local name="$1" key
  while IFS= read -r key; do
    [ -n "$key" ] || continue
    awk -v key="$key" -v name="$name" 'BEGIN {
      n = split(key, k, "."); m = split(name, v, ".")
      if (n != m) exit 1
      for (i = 1; i <= n; i++) if (k[i] != "*" && k[i] != v[i]) exit 1
      exit 0
    }' && return 0
  done <<< "$2"
  return 1
}

handle() {
  local name="${1-}" keys plugin file pair payload="" core
  [ -n "$name" ] || framework.console.output::fail_as "$EXIT_USAGE" "events:emit needs an event's name, such as hey.work.stage.started." "To list them, run: bash hey events:rules"
  shift
  [[ "$name" =~ ^hey(\.[a-z][a-z0-9-]*)+$ ]] || framework.console.output::fail_as "$EXIT_USAGE" "events:emit needs a name like hey.<domain>.<entity>.<verb> (got $name)."
  core=$(cat -- "$CORE_DIR/events.json")
  keys=$(framework.helpers.json::keys "$core" .events)
  while IFS= read -r plugin; do
    file="$plugin/events.json"
    [ ! -f "$file" ] || keys="$keys"$'\n'"$(framework.helpers.json::keys "$(cat -- "$file")" .events)"
  done < <(paths::plugins)
  declared "$name" "$keys" \
    || framework.console.output::fail_as "$EXIT_NOT_FOUND" "There's no dotHey event $name." "To list them, run: bash hey events:rules"
  for pair in "$@"; do
    [[ "$pair" =~ ^[A-Za-z][A-Za-z0-9_-]*=.*$ ]] || framework.console.output::fail_as "$EXIT_USAGE" "events:emit takes its payload as <key>=<value> (got $pair)."
    payload="$payload${payload:+,}$(framework.helpers.json::string "${pair%%=*}"):$(framework.helpers.json::string "${pair#*=}")"
  done
  printf '{"name":%s,"id":%s,"time":%s,"version":%s,"source":{"kind":"emit"},"payload":{%s}}\n' \
    "$(framework.helpers.json::string "$name")" \
    "$(framework.helpers.json::string "hey-$(date +%s)-$$-$RANDOM")" \
    "$(framework.helpers.json::string "$(date -u +%Y-%m-%dT%H:%M:%SZ)")" \
    "$(framework.helpers.json::values "$core" .version)" "$payload"
}
