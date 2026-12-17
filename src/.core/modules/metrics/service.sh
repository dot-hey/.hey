# shellcheck shell=bash

# The activity log: what a harness reports, stored raw for the metrics. In
# <metrics.path>/<harness>/<session>/, events.jsonl holds one event per line
# ({"time", "harness", "event", "input"}, the input as it came), transcripts/
# the harness's own files, and engine.jsonl what the harness's mod saw, hooks
# or not. Nothing is filtered, secrets included, so only the person's account
# can read it and git ignores it.

hey::use framework.helpers.fs framework.helpers.json core.harnesses.harness core.harnesses.capabilities.hooks

METRICS_EVENTS_FILE="events.jsonl"
METRICS_ENGINE_FILE="engine.jsonl"
METRICS_TRANSCRIPTS_DIR="transcripts"
METRICS_SESSION_PATTERN='^[A-Za-z0-9_-]{1,128}$'
# Where an event goes that names no usable session.
METRICS_UNKNOWN_SESSION="unknown"
# How long an event waits for its turn to write, and when a lock left by a run
# that was killed no longer counts.
METRICS_LOCK_TRIES=50
METRICS_LOCK_WAIT=0.1
METRICS_LOCK_STALE_MINUTES=1
# A harness may still be writing its transcript as the event comes.
METRICS_SETTLE_SECONDS=1

core.modules.metrics.service::is_on() {
  core.harnesses.capabilities.hooks::is_recording
}

# The storage path: metrics.path, from dotHey's folder when it's relative.
core.modules.metrics.service::directory() {
  local path
  path=$(hey::setting metrics.path) || return 1
  case "$path" in
    /*) ;;
    *) path="$DOTHEY_ROOT/$path" ;;
  esac
  path=$(framework.helpers.fs::resolve "$path") || return 1
  guards::metrics_directory "$path" \
    || { hey::raise "metrics.path can't be inside .git/." "Please choose another folder in $(hey::relative "$SETTINGS_FILE")."; return 1; }
  printf '%s\n' "$path"
}

# The folder of <harness>'s <session>, private and git-ignored, made when it's
# missing.
core.modules.metrics.service::session_directory() {
  local harness="$1" session="$2" root directory
  root=$(core.modules.metrics.service::directory) || return 1
  root="$root/$harness"
  [[ "$session" =~ $METRICS_SESSION_PATTERN ]] || session="$METRICS_UNKNOWN_SESSION"
  directory="$root/$session"
  # Set as well as masked: a folder's default ACLs win over the mask
  { [ -d "$root" ] || { mkdir -p -- "$root" && chmod 700 "$root"; }; } 2>/dev/null && mkdir -p -- "$directory" 2>/dev/null \
    || { hey::raise "Couldn't create $(hey::relative "$directory") for the activity log."; return 1; }
  [ -f "$root/.gitignore" ] || printf '*\n' > "$root/.gitignore" || return 1
  printf '%s\n' "$directory"
}

# Stores <lines>, the events the harness's mod saw, as they come.
core.modules.metrics.service::record_engine() {
  local harness="$1" session="$2" lines="$3" directory
  [ -n "$lines" ] || return 0
  umask 077
  directory=$(core.modules.metrics.service::session_directory "$harness" "$session") || return 1
  core.modules.metrics.service::append "$directory/$METRICS_ENGINE_FILE" "$lines"
}

# Stores <harness>'s <event> with its <input>, then the transcripts it names
# when the event is one that copies them.
core.modules.metrics.service::record() {
  local harness="$1" event="$2" input="$3" session directory
  umask 077
  session=$(framework.helpers.json::values "$input" "$(core.harnesses.harness::data "$harness" .hooks.record.session)")
  directory=$(core.modules.metrics.service::session_directory "$harness" "$session") || return 1
  core.modules.metrics.service::append "$directory/$METRICS_EVENTS_FILE" \
    "$(core.modules.metrics.service::line "$harness" "$event" "$input")" || return 1
  core.harnesses.capabilities.hooks::is_recorded_as "$harness" copyOn "$event" || return 0
  core.modules.metrics.service::copy_transcripts "$harness" "$event" "$input" "$directory/$METRICS_TRANSCRIPTS_DIR"
}

# An event's line. JSON only has line breaks between its values, never in
# them, so taking those out changes nothing; what isn't one JSON value is kept
# as text.
core.modules.metrics.service::line() {
  local harness="$1" event="$2" input="$3"
  case "$(framework.helpers.json::encoded "$input" .)" in
    "" | *$'\n'*) input=$(framework.helpers.json::string "$input") ;;
    *) input="${input//$'\n'/ }" ;;
  esac
  printf '{"time":"%s","harness":"%s","event":"%s","input":%s}\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$harness" "$event" "$input"
}

# Adds <line> to <file>, one run at a time, as events come in parallel. A
# lock that never frees doesn't lose the line.
core.modules.metrics.service::append() {
  local file="$1" line="$2" lock="$1.lock" tries=0 is_locked=false status=0
  while [ "$tries" -lt "$METRICS_LOCK_TRIES" ]; do
    if mkdir -- "$lock" 2>/dev/null; then
      is_locked=true
      break
    fi
    find "$lock" -maxdepth 0 -mmin +"$METRICS_LOCK_STALE_MINUTES" -exec rmdir {} \; 2>/dev/null || true
    sleep "$METRICS_LOCK_WAIT"
    tries=$((tries + 1))
  done
  [ -e "$file" ] || { : >> "$file" && chmod 600 "$file"; } || status=1
  printf '%s\n' "$line" >> "$file" || status=1
  ! $is_locked || rmdir -- "$lock" 2>/dev/null || true
  return "$status"
}

# Copies the transcripts <input> names into <directory>, at once and again
# when the harness has written more a moment later, unless it waits for <event>.
core.modules.metrics.service::copy_transcripts() {
  local harness="$1" event="$2" input="$3" directory="$4" path source sources=()
  while IFS= read -r path; do
    source=$(framework.helpers.json::values "$input" "$path")
    [[ "$source" == *.jsonl ]] && [ -f "$source" ] || continue
    sources+=("$source")
  done < <(core.harnesses.harness::data "$harness" '.hooks.record.transcripts[]')
  [ ${#sources[@]} -gt 0 ] || return 0
  mkdir -p -- "$directory" || return 1
  core.modules.metrics.service::copy "$directory" "${sources[@]}" || return 1
  ! core.harnesses.capabilities.hooks::is_recorded_as "$harness" waitFor "$event" || return 0
  sleep "$METRICS_SETTLE_SECONDS"
  core.modules.metrics.service::copy "$directory" "${sources[@]}"
}

# Copies each <file> that changed into <directory>, whole or not at all.
core.modules.metrics.service::copy() {
  local directory="$1" source destination
  shift
  for source in "$@"; do
    destination="$directory/${source##*/}"
    ! cmp -s -- "$source" "$destination" || continue
    framework.helpers.fs::write "$destination" < "$source" || return 1
  done
}
