# shellcheck shell=bash

# The session context: SESSION.md, its placeholders filled. dotHey's rules
# are the session regions of DOTHEY.md, verbatim (written once, there); the
# project's rules (top-level context files marked type: rule) and the other
# context files are listed by path and description; the user's preferences
# come in full while short. A section left empty is dropped.

hey::use framework.helpers.frontmatter framework.helpers.json core.guarantees.codes

SESSION_TEMPLATE="$CORE_DIR/SESSION.md"
SESSION_REFERENCE="$CORE_DIR/DOTHEY.md"
SESSION_REPLIES="$CORE_DIR/REPLIES.md"
# What a harness takes in, in bytes, when its adapter doesn't say
# (GUARANTEE_CAPACITY), and the most of USER.md given in full.
SESSION_CAPACITY=9600
SESSION_USER_LIMIT=1536

# Sets GUARANTEE_CONTEXT to the context for a <kind> (session or agent), and
# adds a warning for each file left out or misread.
core.guarantees.session::block() {
  local kind="$1" role file type description rules="" preferences="" index="" status="" version
  while IFS=$'\t' read -r role file; do
    type=$(framework.helpers.frontmatter::field "$file" type)
    description=$(framework.helpers.frontmatter::field "$file" description)
    [ -z "$type" ] || [ "$type" = rule ] || GUARANTEE_WARNINGS+=("dotHey read ${file##*/} as context: its type is \"$type\", and only \"rule\" makes it a rule.")
    case "$role" in
      rule) rules="$rules- $(hey::relative "$file")${description:+: $description}"$'\n' ;;
      preferences) [ "$kind" = agent ] || { core.guarantees.session::preferences "$file"; preferences="$SESSION_PREFERENCES"; } ;;
      index) [ -z "$description" ] || index="$index- $(hey::relative "$file"): $description"$'\n' ;;
    esac
  done < <(core.guarantees.session::files)
  if [ "$kind" != agent ]; then
    status=$(core.guarantees.codes::line "$(core.guarantees.session::status)")
  fi
  version=$(hey::version)
  set -- version "${version:+ · v$version}" \
    status "$status" \
    imperatives "$(core.guarantees.session::imperatives)" \
    rules "${rules%$'\n'}" \
    preferences "$preferences" \
    dothey "$(hey::relative "$DOTHEY_ROOT")" \
    topics "$(awk '/^## / { topic = tolower(substr($0, 4)); gsub(/[^a-z0-9]+/, "-", topic); gsub(/^-|-$/, "", topic); printf "%s%s", sep, topic; sep = ", " }' "$SESSION_REFERENCE" "$SESSION_REPLIES")"
  core.guarantees.session::index "$(core.guarantees.session::render "$@" index "")" "${index%$'\n'}"
  GUARANTEE_CONTEXT=$(core.guarantees.session::render "$@" index "$SESSION_INDEX")
}

# The top-level context files, one "<role>\t<path>" line each: rule (marked
# type: rule), preferences (USER.md), or index (any other). Files with no
# frontmatter, or marked ignore, are left out.
core.guarantees.session::files() {
  local file role
  for file in "$DOTHEY_ROOT"/*.md; do
    [ -f "$file" ] && framework.helpers.frontmatter::exists "$file" || continue
    [ "$(framework.helpers.frontmatter::field "$file" ignore)" != true ] || continue
    role=index
    if [ "$(framework.helpers.frontmatter::field "$file" type)" = rule ]; then
      role=rule
    elif [ "$file" = "$USER_FILE" ]; then
      role=preferences
    fi
    printf '%s\t%s\n' "$role" "$file"
  done
}

# dotHey's imperatives: the session regions of DOTHEY.md, and of REPLIES.md
# only while no output style is selected: dotHey's carries them, and another
# one turns them off.
core.guarantees.session::imperatives() {
  local files=("$SESSION_REFERENCE")
  [ -n "$GUARANTEE_REPLIES_STYLE" ] || files+=("$SESSION_REPLIES")
  awk '/^<!-- session -->$/ { inside = 1; next } /^<!-- \/session -->$/ { inside = 0 } inside' "${files[@]}"
}

# USER.md's body while it's short, into SESSION_PREFERENCES; past the limit,
# its path, with a warning.
core.guarantees.session::preferences() {
  SESSION_PREFERENCES=$(framework.helpers.frontmatter::body "$1")
  [ "$(LC_ALL=C; printf '%s' "$SESSION_PREFERENCES" | wc -c)" -gt "$SESSION_USER_LIMIT" ] || return 0
  GUARANTEE_WARNINGS+=("$(hey::relative "$1") is over $SESSION_USER_LIMIT bytes, so agents get its path rather than its content; shorten it to have it given in full.")
  SESSION_PREFERENCES="- $(hey::relative "$1"): read it before your first reply."
}

# The hey.json keys that name and describe the project (f011).
SESSION_PROJECT_KEYS="name description"

# Whether hey.json holds the project's name and description, each as text with
# more than spaces in it.
core.guarantees.session::has_project() {
  local key value
  for key in $SESSION_PROJECT_KEYS; do
    value=$(hey::json_value "$SETTINGS_FILE" ".project.$key" 2>/dev/null) || return 1
    [[ "$value" == \"* ]] || return 1
    value=$(framework.helpers.json::values "$value" .)
    [ -n "${value//[[:space:]]/}" ] || return 1
  done
}

# The code for where setup stands: READY, or the step that's due.
core.guarantees.session::status() {
  local harnesses pending ready
  if [ -n "$(kernel::pending_migrations 2>/dev/null)" ]; then
    printf 'HEY-MIGRATE\n'
    return 0
  fi
  harnesses=$(hey::state setup.harnesses "[]" 2>/dev/null) || harnesses="[]"
  pending=$(hey::state setup.pending "[]" 2>/dev/null) || pending="[]"
  ready=$(hey::state isReady false 2>/dev/null) || ready=false
  if [ "$harnesses" = "[]" ] || framework.helpers.json::values "$pending" '.[]' | grep -qvx context; then
    printf 'HEY-SETUP\n'
  elif [ "$ready" != true ]; then
    printf 'HEY-CONTEXT\n'
  elif ! core.guarantees.session::has_project; then
    printf 'HEY-PROJECT\n'
  else
    printf 'READY\n'
  fi
}

# SESSION.md's body with each {<name>} replaced by its value (pairs of
# arguments), dropping a "key: {x}" line or a "## " section left empty.
core.guarantees.session::render() {
  local text name
  text=$(framework.helpers.frontmatter::body "$SESSION_TEMPLATE")
  while [ $# -ge 2 ]; do
    name="{$1}"
    text="${text//"$name"/"$2"}"
    shift 2
  done
  printf '%s\n' "$text" | awk '
    function flush() { if (heading != "" && body ~ /[^[:space:]]/) printf "%s%s", heading, body; heading = ""; body = "" }
    /^[a-z]+: *$/ { next }
    /^## / { flush(); heading = $0 "\n"; next }
    heading != "" { body = body $0 "\n"; next }
    { printf "%s\n", $0 }
    END { flush() }
  '
}

# The index lines that fit beside <context> (the context without them) within
# the capacity, in order, into SESSION_INDEX; the files left out are named in
# a warning.
core.guarantees.session::index() {
  local context="$1" line kept="" cut="" size capacity="${GUARANTEE_CAPACITY:-$SESSION_CAPACITY}" room=64
  size=$(LC_ALL=C; printf '%s' "$context" | wc -c)
  [ "$size" -le "$capacity" ] \
    || GUARANTEE_WARNINGS+=("dotHey's session context passes what a session takes in ($capacity bytes), so its end is cut.")
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    if [ -z "$cut" ] && [ $((size + room + $(LC_ALL=C; printf '%s\n%s' "$kept" "$line" | wc -c))) -le "$capacity" ]; then
      kept="$kept$line"$'\n'
    else
      line="${line#- }"
      cut="$cut${cut:+, }${line%%:*}"
    fi
  done <<< "$2"
  [ -z "$cut" ] || GUARANTEE_WARNINGS+=("dotHey's session context is full, so these context files were left out of its index: $cut.")
  SESSION_INDEX="${kept%$'\n'}"
}

# Context for the session's first change (a file write): the project's rules,
# once per session. Its record lives in the system's temp directory, keyed by
# the project and the session, so nothing is left in the project.
core.guarantees.session::first_change() {
  local file rules="" mark
  mark=$(core.guarantees.dispatch::mark first-change) || return 0
  [ ! -e "$mark" ] || return 0
  for file in "$DOTHEY_ROOT"/*.md; do
    [ -f "$file" ] && [ "$(framework.helpers.frontmatter::field "$file" type)" = rule ] \
      && [ "$(framework.helpers.frontmatter::field "$file" ignore)" != true ] || continue
    rules="$rules${rules:+, }$(hey::relative "$file")"
  done
  [ -n "$rules" ] || return 0
  : > "$mark" 2>/dev/null || return 0
  GUARANTEE_CONTEXT="This is the session's first change: the project's rules ($rules) bind it; read any you haven't yet."
}
