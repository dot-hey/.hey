#!/usr/bin/env bash
# install.sh — install dotHey into the current folder.
#
# Downloads dotHey from the repo's main branch into a temporary folder,
# places its src/ here as .hey/ (or --dir <path>), and links dotHey's entry
# point as ./hey. Then, at a terminal (or given setup flags), it hands over to
# bash hey setup, which asks what to link and says when dotHey is ready; with
# no one to ask, it links only AGENTS.md, so any agent finds dotHey, and says
# how to set it up. Nothing that already exists is overwritten: an existing
# dotHey is offered an update or a setup instead. Plugins are never installed
# here: add the ones you trust afterwards with bash hey plugins:add
# <owner>/<name>. Output stays quiet; a failing step shows its output.
#
#   curl -fsSL https://raw.githubusercontent.com/dot-hey/.hey/main/install.sh | bash
#   curl … | bash -s -- --dir .agents/.hey --harness claude,cursor --type parallel --yes

set -euo pipefail

REPO="dot-hey/.hey"
BRANCH="main"
ARCHIVE_URL="https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz"
# A download may take this long, so a stalled connection can't hang the install.
CONNECT_SECONDS=30
DOWNLOAD_SECONDS=300
SOURCE_DIR="src"
MIGRATIONS_DIR=".core/system/migrations"
SETTINGS_FILE="hey.json"
JSON_HELPER=".core/framework/helpers/json.sh"
DEFAULT_DIR=".hey"
ENTRY_FILE="hey"
ENTRY_SOURCE=".core/system/bin/entry"
BOOT_FILE=".core/system/boot.sh"
SELECT_FILE=".core/framework/ui/select.sh"
TEMP_PREFIX=".hey-install."
REQUIRED_COMMANDS=(curl tar gzip mktemp cp mv)
# The look of dotHey's theme (.core/framework/ui/theme.sh), which can't load
# before dotHey is here: its spinner, redrawn every SPINNER_INTERVAL
# seconds, each frame SPINNER_HOLD times, and its colors, icons alone colored.
SPINNER_FRAMES=(◐ ◓ ◑ ◒)
SPINNER_INTERVAL=0.07
SPINNER_HOLD=3
RULE_GLYPH="─"
DEFAULT_COLUMNS=80
# .hey/ in Braille dots over a dithered field, for a terminal at least
# LOGO_COLUMNS wide. A letter starts a color, the one at its place (a, b, ...)
# in LOGO_COLORS (of the 256): lowercase in full, uppercase dimmed. None goes
# past l, as the m of an escape code would be read as one.
LOGO_COLUMNS=72
LOGO_COLORS=(39 33 69 63 99 135 171 207 206 205 204 203)
LOGO_FULL=(a b c d e f g h i j k l)
LOGO_DIM=(A B C D E F G H I J K L)
LOGO=(
  "  A⠁⠄⠁⠄⠁⠄⠅B⠄⠅⠄⠁⠄⠁⠄⠁C⠄⠁⠄⠁⠄⠁⠄⠁D⠄⠁ ⠁               F⠁ ⠁⠄⠁G⠄⠁⠄⠁⠄⠁⠄⠁H⠄⠁⠄⠁⠄⠁⠄⠁ I⠁ ⠁"
  "  A⠁⠄⠁⠅⠕B⢅⠕⢅⠕⢅⠕⠅⠕C⠅⠕⠅⠅⠅⠅⠅⠅D⠅⠅⠅⠅⠅⠅⠅⠅E⠄⠅⠄⠅⠄⠅⠄⠅F⠄⠅⠅⠅⠅⠅⠅⠅G⠅⠅⠅⠅⠅⠅⠅⠅H⠅⠁⠁⠁ ⠁ ⠁I⠄⠁ ⠁"
  "  A⠁⠄⠁⠅B⠅⠅⠕⠅⠕⠅⠕⠅c⢰⣶⣶⣶⡆ C⠑⠅D⠕⠅⠕⠅⠕⠅⠕⢅E⠕⢅⠕⢅⠕⢅⠕⢅F⠕⢅⠕⢅⠕⢅⠕⢅G⠕⢅⠕⢅⠕⠅⠕⠅H⠅⠅h⢠⣿⣿⣿⡟H⢀  I⠁"
  "  A⠁ B⠁⠅⠁⠅⠁⠅⠅⠅C⠅⠅c⢸⣿⣿⣿⡇   D⠑⠅⠕⠅⠕⠅E⠕⢅⠕⠅⠕⠅⠕⢕F⠕⢕⠕⢕⠕⢕⠕⢕G⠕⢕⠕⢕⠕⢅⠕⢅H⠕⢅⠕ h⣾⣿⣿⡿I⢐⢕⠕⠄"
  "  A⠁ B⠁⠄⠁⠅⠁⠅⠁C⠅⠁⠅c⢸⣿⣿⣿⣇d⣤⣶⣶⣶⣤ D⠁⠕E⠅⠕⠁e⣠⣤⣶⣶⣶f⣤⣄F⠁⠑⠁f⢤⣤⣤g⣤⡄G⠑⠕⠅g⢠⣤⣤h⣤⡤ H⠁h⣸⣿⣿⣿i⠃I⢕⢕⠕⠅⠁⠄⠁"
  "  B⠁ ⠁⠄⠁⠄⠁C⠄⠁⠅⠁⠅c⢸⣿⣿d⣿⣿⣿⣿⣿⣿⣿⣿e⡆ E⠁e⣴⣿⣿⣿⡿f⠿⢿⣿⣿⣿⣦  g⢿⣿⣿⣿⡄  ⣿h⣿⣿⣿  ⢠⣿⣿i⣿⡏I⢔⠕⠅⠅⠁ J⠅⠁⠄⠁"
  "  B⠁ ⠁⠄⠁⠅C⠁⠅⠁⠅⠁⠅c⢸⣿d⣿⣿⡏  ⠘⣿⣿e⣿⣿ ⢸⣿⣿⣿⣯f⣤⣤⣤⣼⣿⣿⣿⡇ g⠘⣿⣿⣿⣷ ⣼h⣿⣿⣿⠃  ⣾⣿i⣿⡿I⢐⢕⠕⠅⠅⢀J⠕⢅⠅⠅⠁⠄⠁"
  "  B⠁⠄⠁⠅C⠅⠁c⣴⣶⣶⣄C⠁⠅d⢸⣿⣿⣿⡇   e⣿⣿⣿⣿ ⢸⣿⣿f⣿⡿⠿⠿⠿⠿⠿⠿g⠿⠟  ⠘⣿⣿⣿h⣷⣿⣿⣿⠏  ⣼i⣿⣿⣿⠃I⢕⢕⠕⠅ J⢔⢕⢅⠕⠅⠅⠄K⠁"
  "  B⠁⠅⠅C⢅ c⣿⣿⣿⣿⣿⡇ d⢸⣿⣿⣿⡇D⢄  e⣿⣿⣿⣿E⢐e⠘⢿f⣿⣿⣷⣤⣤⣤⣶⣶g⣶⣶    ⠘⣿h⣿⣿⣿⣿⡟  ⢰i⣿⣿⣿⠇I⢔⠕⠅⠅J⠁⢐⢕⢕⢕⠕⠅⠅K⠅⠁"
  "  B⠁C⠅⠕⢕⢄c⠙⠿⣿⡿d⠟D⢀⢄d⢸⣿⣿⣿⡇E⢕⠕⠄e⣿⣿⣿⣿E⢐F⢕⠕f⠛⠿⣿⣿⣿⣿g⣿⠿⠛      h⢹⣿⣿⣿⡿H⢀  i⣿⣿⣿⡟I⢐⢕⠕J⠅⠅⢀⠕⢕⢕⢕⠕K⠅⠅⠅⠁"
  "  C⠁⠅⠕⢕⢝⢵⢄⠑D⠔⢕⠕⢕⠕⠔⠔⢔E⠔⢕⠕⠅ ⠐⠔⢔F⠔⢕⠕⠅ ⠑⠔⢔G⠔⢔⠔⢕⠄  g⢰h⣶⣶⣾⣿⣿⡿H⢀⢕I⠕i⠘⠛⠛⠛I⢀⢕⢕J⠕⠅ ⠅⠕⢕⠕⢕K⠕⠅⠅⠅⠁"
  "  C⠁⠅⠕⢕⢝⢵D⢝⢵⢄⠁⠑⠅⠁⢁E⢄⠁⠕⠅⠕⠅ ⢄ F⠁⠕⠅⠕⠅   G⠁⠑⠅⠕⠅⠕⠅ h⢸⣿⣿⣿⡿⠟H⢀I⢕⢕⠕⠅⠁⠑⠕⠕J⠕⠅⠅⠁ ⠅⠁⠅K⠕⠅⠕⠅⠅⠅⠁"
  "  C⠁⠅⠕⢕⠝D⢕⢝⢕⢝⢕⢔⢴⢜E⢵⢝⢕⢔⢔⢔⢔⢔F⢕⠕⢄⠔⠄⠄⠄⠅G⠄⠁⠄        H⠐⢔⠔⢔⠕I⢕⠕⠅⠅⠁   J⠁⠁⠁⠁ ⠁ ⠁K⠅⠁⠅⠁⠅⠁⠄⠁"
  "  C⠁⠅⠁D⠅⠕⢕⠕⢕⠝⢕⢝E⢕⢝⢕⢝⢕⢝⢕⢕F⢕⢕⢕⠕⢕⠕⢅⠕G⢅⠕⠅⠅⠅⠁⠄⠁H⠄      ⠑I⠅⠕⠅⠅⠁⠁           K⠁ ⠁⠄⠁⠄⠁ L⠁"
  "  C⠁ D⠁⠅⠁⠅⠕⠅⠕⠅E⠕⠕⠕⠕⠕⠕⠕⠕F⠕⠕⠕⢕⠕⢕⠕⠕G⠕⠅⠕⠅⠕⠅⠕⠅H⠅⠅⠅⠄⠁⠄⠁⠄                  K⠁ ⠁ ⠁ L⠁ ⠁"
  "    D⠁ ⠁ ⠁ E⠁⠁⠁⠁⠁⠅⠁⠅F⠁⠅⠁⠅⠁⠅⠁⠅G⠁⠅⠁⠅⠁⠅⠁⠅H⠁⠅⠁⠅⠁⠅⠁⠅I⠁⠄⠁⠄⠁⠄⠁ J⠁ ⠁ ⠁ ⠁ K⠁ ⠁ ⠁ ⠁ L⠁ ⠁"
)
# The same label as bash hey setup's, which goes on from it.
READY_LABEL="Getting dotHey ready for your project…"
PROGRESS_SHOWN=false
USAGE="Usage: bash install.sh [--dir <path>] [--harness <a,b>] [--type parallel|centralize] [--yes]"

main() {
  local GREEN="" RED="" YELLOW="" MAGENTA="" GRAY="" BOLD="" RESET=""
  if [ -t 1 ] && [ -z "${NO_COLOR-}" ]; then
    GREEN=$'\033[32m' RED=$'\033[31m' YELLOW=$'\033[33m' MAGENTA=$'\033[35m' GRAY=$'\033[90m' BOLD=$'\033[1m' RESET=$'\033[0m'
  fi
  local name="${BOLD}dotHey${RESET}"
  DOTHEY_DIR="$DEFAULT_DIR"
  SETUP_FLAGS=()
  parse_arguments "$@"
  base="$PWD"
  check_requirements
  check_place
  check_existing

  # The system's temporary folder, or the project's when there is none.
  temp=$(mktemp -d "${TMPDIR:-/tmp}/$TEMP_PREFIX"XXXXXX 2>/dev/null) || temp=$(mktemp -d "$base/$TEMP_PREFIX"XXXXXX) \
    || fail "Couldn't create a temporary directory; nothing was installed."
  trap 'rm -rf -- "$temp"' EXIT
  trap 'exit 130' INT TERM HUP
  log="$temp/log"
  spin download_and_unpack
  local source
  source=$(find_source "$temp/tree") || fail "Couldn't find dotHey in the download ($SOURCE_DIR/$BOOT_FILE is missing); nothing was installed."

  check_existing
  rename_paths "$source/$SOURCE_DIR"
  mkdir -p -- "$(dirname -- "$base/$DOTHEY_DIR")"
  mv -- "$source/$SOURCE_DIR" "$base/$DOTHEY_DIR" || fail "Couldn't place dotHey at $base/$DOTHEY_DIR."
  record_version "$temp/dothey.tar.gz"
  record_migrations
  cp -- "$base/$DOTHEY_DIR/$ENTRY_SOURCE" "$base/$ENTRY_FILE" && chmod +x -- "$base/$ENTRY_FILE" || fail "Couldn't write $base/$ENTRY_FILE."
  quietly "Checking bash $ENTRY_FILE" bash "$base/$ENTRY_FILE"
  [ ${#SETUP_FLAGS[@]} -gt 0 ] || can_prompt || quietly "Linking AGENTS.md" env HEY_INTERNAL_CALL=1 bash "$base/$ENTRY_FILE" link -y
  rm -rf -- "$temp"

  # Setup's own output is all that's left on screen: what it asks, its steps,
  # and the send-off.
  if can_prompt; then
    # Flags may be refused before setup draws anything.
    if [ ${#SETUP_FLAGS[@]} -gt 0 ]; then clear_progress; else hand_over; fi
    bash "$base/$ENTRY_FILE" setup ${SETUP_FLAGS[@]+"${SETUP_FLAGS[@]}"} < /dev/tty
  elif [ ${#SETUP_FLAGS[@]} -gt 0 ]; then
    clear_progress
    HEY_INTERNAL_CALL=1 bash "$base/$ENTRY_FILE" setup "${SETUP_FLAGS[@]}"
  else
    clear_progress
    printf '%s%s✓%s %s is installed in %s/.\n' "$BOLD" "$GREEN" "$RESET" "$name" "$DOTHEY_DIR"
    next_steps
  fi
}

# Reads the flags: --dir for the installer, the setup flags handed to bash
# hey setup.
parse_arguments() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --dir)
        [ $# -ge 2 ] || fail "--dir needs a value. $USAGE"
        DOTHEY_DIR="${2%/}"
        shift
        ;;
      --harness | --type)
        [ $# -ge 2 ] || fail "$1 needs a value. $USAGE"
        SETUP_FLAGS+=("$1" "$2")
        shift
        ;;
      -y | --yes) SETUP_FLAGS+=(--yes) ;;
      -h | --help) printf '%s\n' "$USAGE"; exit 0 ;;
      *) fail "Unknown argument: $1. $USAGE" ;;
    esac
    shift
  done
}

# Whether a person can answer: a terminal to read from, and no agent, CI, or
# --no-input asking for none.
can_prompt() {
  [ -z "${AI_AGENT-}" ] && [ "${CLAUDECODE-}" != 1 ] && [ "${HEY_NO_INPUT-}" != 1 ] && [ -z "${CI-}" ] \
    && { : < /dev/tty; } 2>/dev/null
}

# A choice read from the terminal, even when stdin is the script: the
# installed dotHey's select when it has one, else a numbered list; prints the
# number picked.
choose() {
  local question="$1" reply index=1 option picked
  shift
  if [ -f "$base/$DOTHEY_DIR/$SELECT_FILE" ]; then
    picked=$(cd "$base" && bash -c '. "$1"; shift; hey::use framework.ui.select; framework.ui.select::ask "$@"' _ \
      "$base/$DOTHEY_DIR/$BOOT_FILE" "$question" "$@" < /dev/tty) || exit 130
    for option in "$@"; do
      [ "$option" != "$picked" ] || { printf '%s\n' "$index"; return; }
      index=$((index + 1))
    done
  fi
  {
    printf '\n%s%s%s\n' "$BOLD" "$question" "$RESET"
    for option in "$@"; do
      printf '  %s) %s\n' "$index" "$option"
      index=$((index + 1))
    done
    printf 'Choose 1–%s [1]: ' "$#"
  } >&2
  read -r reply < /dev/tty || reply=""
  printf '%s\n' "${reply:-1}"
}

next_steps() {
  printf '   %s%s→%s Set it up for your harnesses: %sbash %s setup%s\n' "$BOLD" "$MAGENTA" "$RESET" "$BOLD" "$ENTRY_FILE" "$RESET"
  printf "   %s%s→%s Or tell your coding agent \"set up dotHey\"; it takes it from there.\n" "$BOLD" "$MAGENTA" "$RESET"
}

fail() {
  clear_progress
  printf '%s%s✗%s %s\n\n' "$BOLD" "$RED" "$RESET" "$*" >&2
  exit 1
}

warn() {
  clear_progress
  printf '%s%s! %s%s\n' "$BOLD" "$YELLOW" "$*" "$RESET"
}

# Runs "$@" with its output kept in $log, shown only if it fails as step $1.
quietly() {
  local label="$1"
  shift
  if ! "$@" >"$log" 2>&1; then
    clear_progress
    printf "%s%s✗%s %s didn't finish:\n" "$BOLD" "$RED" "$RESET" "$label" >&2
    sed 's/^/   /' "$log" >&2
    fail "Please fix the errors above, then run: bash $ENTRY_FILE link"
  fi
}


check_requirements() {
  local command missing=()
  for command in "${REQUIRED_COMMANDS[@]}"; do
    command -v "$command" >/dev/null || missing+=("$command")
  done
  [ ${#missing[@]} -eq 0 ] || fail "dotHey needs ${missing[*]}, which isn't installed here."
}

# Refuses a --dir outside the project, in .git/, or onto .env or the entry.
check_place() {
  if [ "$base" = "/" ] || [ "$base" = "${HOME-}" ]; then
    fail "Please run this from your project's directory, not $base."
  fi
  [ -w "$base" ] || fail "Can't write to $base; please check its permissions."
  case "/$DOTHEY_DIR/" in
    //* | */../* | */./* | */.git/* | "/$ENTRY_FILE/" | /.env/) fail "dotHey can't live in $DOTHEY_DIR: it must be a place in the project, outside .git/." ;;
  esac
}

# An existing dotHey (the hey entry, or the place taken) is never installed
# over: at a terminal, it is offered an update or a setup instead.
check_existing() {
  local name
  for name in "$DOTHEY_DIR" "$ENTRY_FILE"; do
    [ -e "$base/$name" ] || [ -L "$base/$name" ] || continue
    if [ -f "$base/$ENTRY_FILE" ] && can_prompt; then
      case "$(choose "dotHey is already installed here." "Update it (bash $ENTRY_FILE upgrade)" "Run its setup again (bash $ENTRY_FILE setup)" "Cancel")" in
        1) exec bash "$base/$ENTRY_FILE" upgrade < /dev/tty ;;
        2) exec bash "$base/$ENTRY_FILE" setup < /dev/tty ;;
      esac
      exit 0
    fi
    fail "$base/$name already exists, so nothing was installed. To update dotHey, run: bash $ENTRY_FILE upgrade; to set it up again: bash $ENTRY_FILE setup"
  done
}

# Writes dotHey's own paths for a --dir other than .hey/, as bash hey upgrade
# does for the files it brings.
rename_paths() {
  local source="$1" file replacement
  [ "$DOTHEY_DIR" != "$DEFAULT_DIR" ] || return 0
  replacement=$(printf '%s' "$DOTHEY_DIR/" | sed 's/[|&\\]/\\&/g')
  grep -rl --null --binary-files=without-match -F "$DEFAULT_DIR/" "$source" | while IFS= read -r -d '' file; do
    sed "s|\\$DEFAULT_DIR/|$replacement|g" "$file" > "$file.renamed" && cat -- "$file.renamed" > "$file" && rm -f -- "$file.renamed"
  done
}

# HEY_INSTALL_ARCHIVE, a local archive, replaces the download (for tests).
download_and_unpack() {
  mkdir -p -- "$temp/tree"
  if [ -n "${HEY_INSTALL_ARCHIVE-}" ]; then
    [ -f "$HEY_INSTALL_ARCHIVE" ] && cp -- "$HEY_INSTALL_ARCHIVE" "$temp/dothey.tar.gz"
  else
    curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --connect-timeout "$CONNECT_SECONDS" --max-time "$DOWNLOAD_SECONDS" \
      -o "$temp/dothey.tar.gz" "$ARCHIVE_URL"
  fi
  tar -xzf "$temp/dothey.tar.gz" -C "$temp/tree"
}

# Runs "$@" in the background under the logo, a rule, and READY_LABEL, a spinner
# before it on a terminal, where the rule and the label stay until hand_over or clear_progress. Off one,
# the label is a line, left to setup when it runs next and says the same. The
# output is kept in $log and shown only if it fails.
spin() {
  local pid tick=0 columns
  if [ -t 1 ]; then
    columns=$({ stty size < /dev/tty; } 2>/dev/null) || columns=""
    columns="${columns##* }"
    case "$columns" in '' | 0 | *[!0-9]*) columns="$DEFAULT_COLUMNS" ;; esac
    printf '\n'
    [ "$columns" -lt "$LOGO_COLUMNS" ] || draw_logo
    printf '%s' "$GRAY"
    printf "$RULE_GLYPH%.0s" $(seq 1 "$columns")
    printf '%s\n' "$RESET"
    PROGRESS_SHOWN=true
  elif [ ${#SETUP_FLAGS[@]} -eq 0 ]; then
    printf '%s\n' "$READY_LABEL"
  fi
  "$@" >"$log" 2>&1 &
  pid=$!
  while $PROGRESS_SHOWN && kill -0 "$pid" 2>/dev/null; do
    printf '\r%s %s' "${SPINNER_FRAMES[$((tick / SPINNER_HOLD % ${#SPINNER_FRAMES[@]}))]}" "$BOLD$READY_LABEL$RESET"
    tick=$((tick + 1))
    sleep "$SPINNER_INTERVAL"
  done
  if ! wait "$pid"; then
    clear_progress
    printf "%s%s✗%s The download didn't work:\n" "$BOLD" "$RED" "$RESET" >&2
    sed 's/^/   /' "$log" >&2
    fail "Nothing was installed."
  fi
}

# The logo and a blank line, without colors where the terminal hasn't the 256.
draw_logo() {
  local text index full="" dim=""
  text=$(printf '%s\n' "${LOGO[@]}")
  for index in "${!LOGO_COLORS[@]}"; do
    if has_gradient; then
      full=$'\033[0;38;5;'"${LOGO_COLORS[index]}m"
      dim=$'\033[0;2;38;5;'"${LOGO_COLORS[index]}m"
    fi
    text="${text//${LOGO_FULL[index]}/$full}"
    text="${text//${LOGO_DIM[index]}/$dim}"
  done
  printf '%s%s\n\n' "$text" "$RESET"
}

has_gradient() {
  [ -n "$RESET" ] || return 1
  case "${TERM-}:${COLORTERM-}" in *256color* | *:truecolor | *:24bit) ;; *) return 1 ;; esac
}

# Takes the rule and the label off the screen, for what is printed next.
clear_progress() {
  ! $PROGRESS_SHOWN || printf '\r\033[A\033[J'
  PROGRESS_SHOWN=false
}

# Puts the cursor back on the rule: setup draws the same rule and label over
# them, so the two runs look like one.
hand_over() {
  ! $PROGRESS_SHOWN || printf '\r\033[A'
  PROGRESS_SHOWN=false
}

# Prints the unpacked archive's single top-level folder, named after the repo
# and branch, which holds dotHey's source: hidden, as the repo's name starts
# with a dot.
find_source() {
  local top
  for top in "$1"/*/ "$1"/.[!.]*/; do
    if [ -f "$top$SOURCE_DIR/$BOOT_FILE" ]; then
      printf '%s\n' "${top%/}"
      return
    fi
  done
  return 1
}

# Sets <path> to <json> in the state of .hey/hey.json with dotHey's
# own JSON helper, the rest of the file left as shipped.
set_state() {
  local settings="$base/$DOTHEY_DIR/$SETTINGS_FILE" document
  # shellcheck source=/dev/null
  document=$(. "$base/$DOTHEY_DIR/$JSON_HELPER" && framework.helpers.json::set "$(cat -- "$settings")" ".state.$1" "$2" --keep-format) \
    && printf '%s\n' "$document" > "$settings" \
    || warn "Couldn't record state.$1 in $SETTINGS_FILE."
}

# A fresh install has nothing to migrate: every migration it ships is applied.
record_migrations() {
  local file list=""
  for file in "$base/$DOTHEY_DIR/$MIGRATIONS_DIR"/*.sh; do
    [ -f "$file" ] || continue
    file="${file##*/}"
    list="$list${list:+, }\"${file%.sh}\""
  done
  set_state migrations "[$list]"
}

# GitHub archives carry their commit in a pax header; hey upgrade diffs
# against it to know what it may remove. Without it, the first update just
# removes nothing.
record_version() {
  local commit
  commit=$(gzip -dc -- "$1" 2>/dev/null | head -c 1024 | tr -d '\000' | grep -ao 'comment=[0-9a-f]\{40\}' | cut -d= -f2 || true)
  if [ -n "$commit" ]; then
    set_state commit "\"$commit\""
  else
    warn "Couldn't read the installed version; the first bash hey upgrade won't clean up stale files."
  fi
}

# Called last, so a download cut short runs nothing at all.
main "$@"
