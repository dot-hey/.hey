# shellcheck shell=bash

# What a tool call does, worked out once and shared by every guard: the
# programs it runs, the files it reads and writes, where it connects. A guard
# decides on that, never on the words in a command. calls/read.awk reads the
# command and says what its records hold; what a program does on its own can't
# be told from here (protection.sh watches over that).

hey::use framework.helpers.fs

CALLS_READER="$CORE_DIR/guarantees/calls/read.awk"
CALLS_FIELD=$'\037'
CALLS_UNKNOWN=$'\035'
CALLS_MARK=$'\034'
# An unquoted *, ?, or [, as the reader writes them.
CALLS_GLOBS=$'\005\006\016'
CALLS_COMMAND=""
CALLS_RECORDS=""
CALLS_DIRECTORIES=()

# The records of GUARANTEE_COMMAND, into CALLS_RECORDS; fails when a command
# the shell would run can't be read.
core.guarantees.calls::read() {
  [ "$CALLS_COMMAND" != "$GUARANTEE_COMMAND" ] || return 0
  CALLS_RECORDS=$(printf '%s' "$GUARANTEE_COMMAND" | LC_ALL=C awk -v cwd="$(core.guarantees.calls::directory)" -f "$CALLS_READER") || return 1
  if [[ $'\n'"$CALLS_RECORDS"$'\n' == *$'\nE\n'* ]] && bash -n -c "$GUARANTEE_COMMAND" 2>/dev/null; then
    return 1
  fi
  CALLS_COMMAND="$GUARANTEE_COMMAND"
}

# Where the call starts.
core.guarantees.calls::directory() {
  [ -d "${GUARANTEE_DIRECTORY-}" ] && printf '%s\n' "$GUARANTEE_DIRECTORY" || printf '%s\n' "$BASE"
}

# Runs <callback> <use> <path> <real path> for every path the call names,
# until one fails: <use> is C (given to a program), I (read), O (written) or X
# (removed, moved or re-permissioned, with all in it). A path with a part only
# known as it runs keeps CALLS_UNKNOWN in its place.
core.guarantees.calls::each_path() {
  local callback="$1" use fields index first
  CALLS_DIRECTORIES=("$(core.guarantees.calls::directory)")
  while IFS="$CALLS_FIELD" read -r -a fields; do
    use="${fields[0]-}"
    case "$use" in
      C)
        first=7
        for ((index = first; index < ${#fields[@]}; index++)); do
          [ "${fields[index]:0:1}" = W ] || continue
          core.guarantees.calls::each_candidate "$callback" C "${fields[index]:1}" || return 1
        done
        case "${fields[first]-}" in
          Wcd | Wpushd) core.guarantees.calls::enter "${fields[first + 1]-W}" ;;
        esac
        ;;
      I) [ "${fields[2]-}" != "<" ] || core.guarantees.calls::each_candidate "$callback" I "${fields[3]-}" || return 1 ;;
      O | X) core.guarantees.calls::each_candidate "$callback" "$use" "${fields[2]-}" || return 1 ;;
    esac
  done <<< "$CALLS_RECORDS"
}

# A cd among the commands: the ones after it may run there.
core.guarantees.calls::enter() {
  local word="${1:1}" here directories=("${CALLS_DIRECTORIES[@]}") found
  [[ "$word" != *["$CALLS_UNKNOWN$CALLS_MARK$CALLS_GLOBS"]* ]] || return 0
  for here in "${directories[@]}"; do
    case "$word" in /*) ;; *) word="$here/$word" ;; esac
    framework.helpers.fs::resolve_to found "$word" && [ -d "$found" ] || continue
    CALLS_DIRECTORIES+=("$found")
  done
}

# The paths a word can stand for: the word itself, and the value an option
# carries (--file=x, -Cx, of=x).
core.guarantees.calls::each_candidate() {
  local callback="$1" use="$2" word="$3"
  case "$word" in
    "" | - | --) return 0 ;;
    file://*) word="${word#file://}" ;;
    [a-zA-Z]*://*) return 0 ;;
  esac
  case "$word" in
    -*=*) core.guarantees.calls::each_expansion "$callback" "$use" "${word#*=}" ;;
    --*) return 0 ;;
    -*) core.guarantees.calls::each_expansion "$callback" "$use" "${word:2}" ;;
    *=*)
      core.guarantees.calls::each_expansion "$callback" "$use" "$word" \
        && core.guarantees.calls::each_expansion "$callback" "$use" "${word#*=}"
      ;;
    *) core.guarantees.calls::each_expansion "$callback" "$use" "$word" ;;
  esac
}

# <word> as the files it names, from every directory the call may be in.
core.guarantees.calls::each_expansion() {
  local callback="$1" use="$2" word="$3" here path real pattern files=()
  [ -n "$word" ] || return 0
  if [[ "$word" == *["$CALLS_UNKNOWN$CALLS_MARK"]* ]]; then
    "$callback" "$use" "$word" "$word"
    return
  fi
  for here in "${CALLS_DIRECTORIES[@]}"; do
    case "$word" in /*) path="$word" ;; *) path="$here/$word" ;; esac
    if [[ "$word" == *["$CALLS_GLOBS"]* ]]; then
      pattern=$(core.guarantees.calls::pattern "$path")
      files=()
      # Unquoted to expand, and only that: no IFS, so no splitting
      # shellcheck disable=SC2086
      while IFS= read -r real; do files+=("$real"); done < <(IFS=; set +f; printf '%s\n' $pattern)
    else
      # Quoted, a pattern's signs are only text: no file, no path
      [[ "$word" != *[*?[]* ]] || [ -e "$path" ] || continue
      files=("$path")
    fi
    for path in ${files[@]+"${files[@]}"}; do
      framework.helpers.fs::resolve_to real "$path" || real="$path"
      "$callback" "$use" "$path" "$real" || return 1
    done
  done
}

# <path> as a pattern the shell expands: only its unquoted signs are special.
core.guarantees.calls::pattern() {
  printf '%s' "$1" | LC_ALL=C sed 's/[][*?\\]/\\&/g' | LC_ALL=C tr '\005\006\016' '*?['
}

# The paths the call's own fields name (a file tool's), as <path> and <real
# path> in turn.
core.guarantees.calls::files() {
  local path real
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in /*) ;; *) path="$(core.guarantees.calls::directory)/$path" ;; esac
    framework.helpers.fs::resolve_to real "$path" || real="$path"
    printf '%s\n%s\n' "$path" "$real"
  done <<< "$GUARANTEE_PATHS"
}
