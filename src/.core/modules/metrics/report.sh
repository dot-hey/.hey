# shellcheck shell=bash

# What a session stored in the activity log comes to, as one JSON document.
# Every number is read from the log's lines: engine.jsonl, what the harness's
# mod saw, and events.jsonl, what its hooks sent. What a session doesn't have is
# null and named under "missing", never zero. The log is data someone may have
# changed: its values stay JSON text from end to end, and only awk counts them.

hey::use framework.helpers.json core.harnesses.harness core.modules.metrics.service

# A line's opening, as service.sh and the mod write it.
REPORT_HEAD='^\{"time":"[^"]*","harness":"[^"]*","event":"'
# The awk functions every count uses: a value that is no number counts as none.
REPORT_NUMBER='
  function number(value) { return value ~ /^[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$/ ? value + 0 : 0 }
'
# And those of a list: what's seen, in order, each printed by the program's row.
REPORT_LIST='
  function seen(key) { if (!(key in known)) { known[key] = 1; order[++count] = key } }
  function print_list(   i) { printf "["; for (i = 1; i <= count; i++) printf "%s%s", (i > 1 ? "," : ""), row(order[i]); printf "]\n" }
'

# The stored session <name>'s folder, or the latest one's; fails when there's
# none. A link is never followed.
core.modules.metrics.report::find() {
  local name="${1-}" root harness directory file newest="" found=""
  root=$(core.modules.metrics.service::directory) || return 1
  for harness in "$root"/*/; do
    harness="${harness%/}"
    [ -d "$harness" ] && [ ! -L "$harness" ] || continue
    for directory in "$harness"/${name:-*}/; do
      directory="${directory%/}"
      [ -d "$directory" ] && [ ! -L "$directory" ] || continue
      for file in "$directory/$METRICS_ENGINE_FILE" "$directory/$METRICS_EVENTS_FILE"; do
        [ -f "$file" ] && [ ! -L "$file" ] || continue
        [ -z "$newest" ] || [ "$file" -nt "$newest" ] || continue
        newest="$file"
        found="$directory"
      done
    done
  done
  [ -n "$found" ] && printf '%s\n' "$found"
}

# Whether <file> of the log is there to read.
core.modules.metrics.report::has() {
  [ -f "$1" ] && [ ! -L "$1" ]
}

# The mod's lines of <event> in <phase>.
core.modules.metrics.report::engine() {
  ! core.modules.metrics.report::has "$REPORT_ENGINE" \
    || LC_ALL=C grep -E "$REPORT_HEAD${1//./\\.}\",\"call\":[0-9]+,\"phase\":\"$2\".*\}\$" "$REPORT_ENGINE" || true
}

# The lines of the hook's <event>: as the hooks sent it, or else as the mod saw
# it.
core.modules.metrics.report::hook() {
  if core.modules.metrics.report::has "$REPORT_EVENTS"; then
    LC_ALL=C grep -E "$REPORT_HEAD$1\",\"input\":.*\}\$" "$REPORT_EVENTS" || true
  else
    core.modules.metrics.report::engine "classic.$1" started
  fi
}

# The value at each <path> of <lines>, as JSON, tab-separated: one row per
# line, null where there's none.
core.modules.metrics.report::values() {
  local lines="$1" path column rows="" line
  shift
  [ -n "$lines" ] || return 0
  for path in "$@"; do
    column=$(framework.helpers.json::encoded "$lines" "$path")
    # One that can't be read stops the rest, so each is read on its own
    if [ "$(wc -l <<< "$column")" -ne "$(wc -l <<< "$lines")" ]; then
      column=$(while IFS= read -r line; do
        line=$(framework.helpers.json::encoded "$line" "$path" | head -n 1)
        printf '%s\n' "${line:-null}"
      done <<< "$lines")
    fi
    if [ -z "$rows" ]; then rows="$column"; else rows=$(paste <(printf '%s\n' "$rows") <(printf '%s\n' "$column")); fi
  done
  printf '%s\n' "$rows"
}

# Runs the awk <program> on the rows on stdin, with the counting functions.
core.modules.metrics.report::count() {
  LC_ALL=C awk -F '\t' "$REPORT_NUMBER $1"
}

# The same for a <program> that prints a list, and defines row(<key>).
core.modules.metrics.report::list() {
  core.modules.metrics.report::count "$REPORT_LIST $1"
}

# "turns", "durationMs": the main conversation's, a subagent's being part of
# its own.
core.modules.metrics.report::turns() {
  if core.modules.metrics.report::has "$REPORT_ENGINE"; then
    core.modules.metrics.report::values "$(core.modules.metrics.report::engine turn.complete started)" .input.durationMs .input.agentId \
      | core.modules.metrics.report::count '$2 == "null" { turns++; ms += number($1) } END { printf "\"turns\":%d,\"durationMs\":%.0f\n", turns, ms }'
  else
    core.modules.metrics.report::values "$(core.modules.metrics.report::hook Stop)" .event \
      | core.modules.metrics.report::count 'END { printf "\"turns\":%d,\"durationMs\":null\n", NR }'
  fi
}

core.modules.metrics.report::cost() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine session.measure started)" .input.cost.usd \
    | core.modules.metrics.report::count '$1 != "null" { usd = number($1); has = 1 } END { if (has) printf "{\"usd\":%s}\n", usd; else print "null" }'
}

core.modules.metrics.report::tokens() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine turn.step ended)" .result.usage.cache_read_input_tokens \
    .result.usage.cache_creation_input_tokens .result.usage.input_tokens .result.usage.output_tokens \
    | core.modules.metrics.report::count '
      $1 $2 $3 $4 != "nullnullnullnull" { has = 1; read += number($1); written += number($2); fresh += number($3); output += number($4) }
      END { if (has) printf "{\"read\":%.0f,\"written\":%.0f,\"new\":%.0f,\"output\":%.0f}\n", read, written, fresh, output; else print "null" }'
}

core.modules.metrics.report::tools() {
  {
    core.modules.metrics.report::values "$(core.modules.metrics.report::hook PostToolUse)" .input.tool_name .input.duration_ms | sed $'s/$/\t0/'
    core.modules.metrics.report::values "$(core.modules.metrics.report::hook PostToolUseFailure)" .input.tool_name .input.duration_ms | sed $'s/$/\t1/'
  } | core.modules.metrics.report::list '
    function row(name) { return sprintf("{\"name\":%s,\"calls\":%d,\"failed\":%d,\"durationMs\":%.0f}", name, calls[name], failed[name], ms[name]) }
    $1 != "null" { seen($1); calls[$1]++; failed[$1] += $3; ms[$1] += number($2) }
    END { print_list() }'
}

# A request names no call, so one was allowed when a call of the same tool with
# the same input ran.
core.modules.metrics.report::permissions() {
  local event
  for event in PostToolUse PostToolUseFailure PermissionRequest; do
    core.modules.metrics.report::values "$(core.modules.metrics.report::hook "$event")" .input.tool_name .input.tool_input | sed "s/^/$event"$'\t/'
  done | core.modules.metrics.report::count '
    { call = $2 "\t" $3 }
    $1 != "PermissionRequest" { ran[call]++; next }
    { asked++; if (ran[call] > 0) { ran[call]--; allowed++ } }
    END { printf "{\"asked\":%d,\"allowed\":%d}\n", asked, allowed }'
}

# The work of each feature by stage, as the mod measured it.
core.modules.metrics.report::features() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine hey.metrics.usage ended)" .result.feature .result.stage .result.ms \
    .result.usd .result.tokens.read .result.tokens.written .result.tokens.new .result.tokens.output \
    | core.modules.metrics.report::list '
      function row(key) {
        split(key, name, "\t")
        return sprintf("{\"feature\":%s,\"stage\":%s,\"durationMs\":%.0f,\"usd\":%s,\"tokens\":{\"read\":%.0f,\"written\":%.0f,\"new\":%.0f,\"output\":%.0f}}", \
          name[1], name[2], ms[key], (key in usd ? usd[key] : "null"), read[key], written[key], fresh[key], output[key])
      }
      $2 != "null" {
        key = $1 "\t" $2
        seen(key)
        ms[key] += number($3); read[key] += number($5); written[key] += number($6); fresh[key] += number($7); output[key] += number($8)
        if ($4 != "null") usd[key] += number($4)
      }
      END { print_list() }'
}

# Each skill with how long its text is, and how many times it was loaded.
core.modules.metrics.report::skills() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine skill.prompt started)" .input.skill .input.text \
    | core.modules.metrics.report::list '
      function row(name) { return sprintf("{\"name\":%s,\"characters\":%d,\"loads\":%d}", name, size[name], loads[name]) }
      $1 != "null" {
        seen($1)
        gsub(/\\u[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]|\\./, "x", $2)
        # A character past ASCII is one byte that starts it and others after
        gsub(/[\200-\277]/, "", $2)
        size[$1] = length($2) - 2
        loads[$1]++
      }
      END { print_list() }'
}

core.modules.metrics.report::refusals() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine tool.call ended)" .result.deny \
    | core.modules.metrics.report::list '
      function row(code) { return sprintf("{\"code\":\"%s\",\"count\":%d}", code, times[code]) }
      match($1, /HEY-G-[A-Z]+/) { code = substr($1, RSTART, RLENGTH); seen(code); times[code]++ }
      END { print_list() }'
}

# What the harness and its hooks added to messages, left out ones aside.
core.modules.metrics.report::reminders() {
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine prompt.attachment ended)" .result.text \
    | core.modules.metrics.report::count '$1 != "null" { sent++ } END { print sent + 0 }'
}

# How long the harness waited for the events dotHey's hooks answer, any other
# hook on them included.
core.modules.metrics.report::added() {
  local harness="$1" event
  while IFS= read -r event; do
    core.modules.metrics.report::engine "classic.$event" started
    core.modules.metrics.report::engine "classic.$event" ended
  done < <(core.harnesses.harness::data "$harness" '.hooks.events[]') \
    | LC_ALL=C sed -nE 's/^\{"time":"[0-9-]+T([0-9]+):([0-9]+):([0-9.]+)Z",.*"call":([0-9]+),"phase":"([a-z]+)".*/\1\t\2\t\3\t\4\t\5/p' \
    | core.modules.metrics.report::count '
      { at = ($1 * 3600 + $2 * 60 + $3) * 1000 }
      $5 == "started" { since[$4] = at; next }
      $4 in since { ms += at - since[$4] + (at < since[$4] ? 86400000 : 0); delete since[$4] }
      END { printf "%.0f\n", ms }'
}

# The sections of the harness's own instructions about what dotHey's also are
# (harness.json, instructions.overlapping[]).
core.modules.metrics.report::overlaps() {
  local known
  known=$(core.harnesses.harness::data "$1" '.instructions.overlapping[]' | framework.helpers.json::lines)
  core.modules.metrics.report::values "$(core.modules.metrics.report::engine prompt.section started)" .input.name \
    | { grep -xF -- "${known:-none}" || true; } \
    | core.modules.metrics.report::list 'function row(name) { return name } { seen($1) } END { print_list() }'
}

# What the session lacks: a file of the log, its end (it's still going, or was
# cut), or lines that were cut short.
core.modules.metrics.report::missing() {
  local file
  {
    core.modules.metrics.report::has "$REPORT_ENGINE" || printf '%s\n' "$METRICS_ENGINE_FILE"
    core.modules.metrics.report::has "$REPORT_EVENTS" || printf '%s\n' "$METRICS_EVENTS_FILE"
    [ -n "$(core.modules.metrics.report::hook SessionEnd)$(core.modules.metrics.report::engine session.end started)" ] || printf 'end\n'
    for file in "$REPORT_ENGINE" "$REPORT_EVENTS"; do
      ! core.modules.metrics.report::has "$file" || LC_ALL=C grep -qvE '^\{"time":.*\}$' "$file" && core.modules.metrics.report::has "$file" && printf 'lines\n'
    done | head -n 1
  } | framework.helpers.json::lines | paste -sd, -
}

# The numbers of the session stored in <directory>, as one JSON object.
core.modules.metrics.report::document() {
  local directory="$1" harness session part value document
  session="${directory##*/}"
  harness="${directory%/*}"
  harness="${harness##*/}"
  REPORT_ENGINE="$directory/$METRICS_ENGINE_FILE"
  REPORT_EVENTS="$directory/$METRICS_EVENTS_FILE"
  document="{\"session\":$(framework.helpers.json::string "$session"),\"harness\":$(framework.helpers.json::string "$harness"),$(core.modules.metrics.report::turns)"
  for part in cost tokens tools permissions features skills refusals reminders added overlaps; do
    value=null
    case "$part" in
      tools | permissions) value=$("core.modules.metrics.report::$part") ;;
      *) ! core.modules.metrics.report::has "$REPORT_ENGINE" || value=$("core.modules.metrics.report::$part" "$harness") ;;
    esac
    [ "$part" != added ] || part=addedMs
    document="$document,\"$part\":${value:-null}"
  done
  printf '%s,"missing":[%s]}\n' "$document" "$(core.modules.metrics.report::missing)"
}
