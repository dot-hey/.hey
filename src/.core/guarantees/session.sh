# shellcheck shell=bash

# The session context (f012): SESSION.md's frame around DOTHEY.md, in full,
# then the paths to read, in order: the project, its context, the rules, the
# user's preferences, and dotHey's status code. Nothing of any other file
# reaches it, and no part of DOTHEY.md is picked out. A subagent gets
# SUBAGENT.md's frame: the paths of the rules and the preferences.

hey::use framework.helpers.frontmatter framework.helpers.fs framework.helpers.json core.guarantees.codes

SESSION_TEMPLATE="$CORE_DIR/SESSION.md"
SESSION_AGENT_TEMPLATE="$CORE_DIR/SUBAGENT.md"
SESSION_REFERENCE="$CORE_DIR/DOTHEY.md"
SESSION_REPLIES="$CORE_DIR/REPLIES.md"
SESSION_PRODUCT="PRODUCT.md"
# Where SESSION.md takes DOTHEY.md's body.
SESSION_DOTHEY_SLOT="{dothey}"
# What a harness takes in, in bytes, when its adapter doesn't say
# (GUARANTEE_CAPACITY).
SESSION_CAPACITY=9600
# UNUSED (d004): the most of USER.md once given in full; USER.md is a rule
# now, loaded from the rules folder, and the session names only its path.
SESSION_USER_LIMIT=1536
# The names of the files the session names: any other is left out, so no
# name can break a line or a list.
SESSION_NAME_PATTERN='^[A-Za-z0-9][A-Za-z0-9._-]*[.]md$'

# Sets GUARANTEE_CONTEXT to the context for a <kind> (session or agent), and
# adds a warning for each file left out or misread.
core.guarantees.session::block() {
  local kind="$1" role file type product="" context="" rules="" preferences="" version dothey frame
  while IFS=$'\t' read -r role file; do
    type=$(framework.helpers.frontmatter::field "$file" type)
    [ -z "$type" ] || [ "$type" = rule ] || GUARANTEE_WARNINGS+=("dotHey read ${file##*/} as context: its type is \"$type\", and only \"rule\" makes it a rule.")
    file=$(hey::relative "$file")
    case "$role" in
      index)
        if [ "${file##*/}" = "$SESSION_PRODUCT" ]; then product="$file"; else context="$context${context:+, }$file"; fi
        ;;
      rule) rules="$rules${rules:+, }$file" ;;
      preferences) preferences="$file" ;;
    esac
  done < <(core.guarantees.session::files)
  version=$(hey::version)
  if [ "$kind" = agent ]; then
    GUARANTEE_CONTEXT=$(core.guarantees.session::render "$SESSION_AGENT_TEMPLATE" version "${version:+ · v$version}" \
      dothey "$(hey::relative "$SESSION_REFERENCE")" rules "$rules" preferences "$preferences")
    return 0
  fi
  set -- version "${version:+ · v$version}" \
    status "$(core.guarantees.codes::line "$(core.guarantees.session::status)")" \
    product "$product" context "$context" rules "$rules" preferences "$preferences"
  # DOTHEY.md goes in last, as it is: nothing of it is rendered or dropped
  frame=$(core.guarantees.session::render "$SESSION_TEMPLATE" "$@")
  dothey=$(framework.helpers.frontmatter::body "$SESSION_REFERENCE")
  GUARANTEE_CONTEXT="${frame%%"$SESSION_DOTHEY_SLOT"*}$dothey${frame#*"$SESSION_DOTHEY_SLOT"}"
  core.guarantees.session::fits "$GUARANTEE_CONTEXT" && return 0
  GUARANTEE_WARNINGS+=("$(hey::relative "$SESSION_REFERENCE") is too long for what a session takes in (${GUARANTEE_CAPACITY:-$SESSION_CAPACITY} bytes), so sessions are told to read it rather than given it; shorten it to have it given in full.")
  dothey="Read \`$(hey::relative "$SESSION_REFERENCE")\` now, in full, and follow it."
  GUARANTEE_CONTEXT="${frame%%"$SESSION_DOTHEY_SLOT"*}$dothey${frame#*"$SESSION_DOTHEY_SLOT"}"
}

# Whether <context> fits what the harness takes in.
core.guarantees.session::fits() {
  [ "$(LC_ALL=C; printf '%s' "$1" | wc -c)" -le "${GUARANTEE_CAPACITY:-$SESSION_CAPACITY}" ]
}

# The top-level context files, one "<role>\t<path>" line each: preferences
# (USER.md, whatever its type), rule (marked type: rule), or index (any
# other). Files with no frontmatter, marked ignore, named outside
# SESSION_NAME_PATTERN, or leading out of the project are left out.
core.guarantees.session::files() {
  local file role
  for file in "$DOTHEY_ROOT"/*.md; do
    [[ "${file##*/}" =~ $SESSION_NAME_PATTERN ]] || continue
    [ -f "$file" ] && framework.helpers.fs::within "$file" "$BASE" > /dev/null && framework.helpers.frontmatter::exists "$file" || continue
    [ "$(framework.helpers.frontmatter::field "$file" ignore)" != true ] || continue
    role=index
    if [ "$file" = "$USER_FILE" ]; then
      role=preferences
    elif [ "$(framework.helpers.frontmatter::field "$file" type)" = rule ]; then
      role=rule
    fi
    printf '%s\t%s\n' "$role" "$file"
  done
}

# UNUSED (d004): the session context gives DOTHEY.md whole, so no region of it
# or of REPLIES.md is picked out any more.
# dotHey's imperatives: the session regions of DOTHEY.md, and of REPLIES.md
# only while no output style is selected: dotHey's carries them, and another
# one turns them off.
core.guarantees.session::imperatives() {
  local files=("$SESSION_REFERENCE")
  [ -n "$GUARANTEE_REPLIES_STYLE" ] || files+=("$SESSION_REPLIES")
  awk '/^<!-- session -->$/ { inside = 1; next } /^<!-- \/session -->$/ { inside = 0 } inside' "${files[@]}"
}

# UNUSED (d004): USER.md is a rule, loaded from the rules folder; the session
# context names only its path.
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

# <template>'s body with each {<name>} replaced by its value (pairs of
# arguments after it), dropping a "key: {x}" line or a "## " section left
# empty, and a "- <label>: {x}" line left empty.
core.guarantees.session::render() {
  local text name template="$1"
  shift
  text=$(framework.helpers.frontmatter::body "$template")
  while [ $# -ge 2 ]; do
    name="{$1}"
    text="${text//"$name"/"$2"}"
    shift 2
  done
  printf '%s\n' "$text" | awk '
    function flush() { if (heading != "" && body ~ /[^[:space:]]/) printf "%s%s", heading, body; heading = ""; body = "" }
    /^[a-z]+: *$/ { next }
    /^- [^:]+: *$/ { next }
    /^## / { flush(); heading = $0 "\n"; next }
    heading != "" { body = body $0 "\n"; next }
    { printf "%s\n", $0 }
    END { flush() }
  '
}

# UNUSED (d004): the session context names paths only, well within what a
# session takes in, so nothing is trimmed; an oversized DOTHEY.md is named
# instead (::block).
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
# and the plan work of several stages needs (f014), once per session. Its record lives in the system's temp directory, keyed by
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
  GUARANTEE_CONTEXT="This is the session's first change: the project's rules ($rules) bind it; read any you haven't yet. If the work takes more than one stage, and neither a dotHey skill nor a plan covers it, plan it now: bash hey work:start \"<title>\" --stages <stage>,<stage> (bash hey work:start --help lists them)."
}
