# shellcheck shell=bash

DESCRIPTION="Print just the frontmatter of dotHey's docs."
JSON=true

hey::use framework.console.args framework.helpers.frontmatter framework.helpers.fs framework.console.output framework.helpers.json framework.ui.rule

SCAN_MISSING_FRONTMATTER="(no frontmatter)"

usage() {
  cat <<EOF
Prints each Markdown file's frontmatter, without its body, so a directory of
docs can be surveyed cheaply before reading any of them in full.

Usage:
  bash hey frontmatter:show <path> [--all]

Arguments:
  <path>       A directory (every *.md directly in it) or one Markdown file,
               inside $DOTHEY_NAME/; relative to $DOTHEY_NAME/ wherever you run it.

Options:
  --all        Also list a directory's files marked ignore: true.
  --json       [{"file", "frontmatter": {<key>: <value>} or null}], one per file.
  -h, --help   Show this help.

Examples:
  bash hey frontmatter:show Features
  bash hey frontmatter:show Decisions/d002--no-soft-deletes.md

Notes:
  - A file without frontmatter shows as $SCAN_MISSING_FRONTMATTER.
  - A directory's files marked ignore: true (unfilled, or switched off) are
    left out unless --all is given; a file named on its own is always shown.
EOF
}

# <file>'s frontmatter as a JSON object of its "key: value" lines (a line
# without a key continues the value above), or null without one.
frontmatter_json() {
  local line key="" value="" pairs=""
  framework.helpers.frontmatter::exists "$1" || { printf 'null'; return; }
  while IFS= read -r line; do
    if [[ "$line" =~ ^([A-Za-z0-9_-]+):[[:space:]]*(.*)$ ]]; then
      [ -z "$key" ] || pairs="$pairs${pairs:+,}$(framework.helpers.json::string "$key"):$(framework.helpers.json::string "$value")"
      key="${BASH_REMATCH[1]}"
      value="${BASH_REMATCH[2]}"
      [[ ! "$value" =~ ^\"(.*)\"$ ]] || value="${BASH_REMATCH[1]}"
    elif [ -n "$key" ] && [ "$line" != --- ]; then
      value="$value${value:+$'\n'}$line"
    fi
  done < <(framework.helpers.frontmatter::block "$1")
  [ -z "$key" ] || pairs="$pairs${pairs:+,}$(framework.helpers.json::string "$key"):$(framework.helpers.json::string "$value")"
  printf '{%s}' "$pairs"
}

print_frontmatter() {
  local file="$1" label="$2"
  if $HEY_JSON; then
    printf '{"file":%s,"frontmatter":%s}\n' "$(framework.helpers.json::string "$label")" "$(frontmatter_json "$file")"
    return
  fi
  framework.console.output::line "$label"
  if framework.helpers.frontmatter::exists "$file"; then
    framework.helpers.frontmatter::block "$file"
  else
    framework.console.output::line "$SCAN_MISSING_FRONTMATTER"
  fi
}

scan_directory() {
  local directory="$1" label="$2" file found=false
  for file in "$directory"/*.md; do
    [ -e "$file" ] || continue
    if ! framework.helpers.fs::within "$file" "$DOTHEY_ROOT" >/dev/null; then
      framework.console.output::warn "Skipped $label/$(basename -- "$file"): it leads outside $DOTHEY_NAME/."
      continue
    fi
    $SCAN_ALL || ! is_ignored "$file" || continue
    $HEY_JSON || ! $found || framework.ui.rule::show
    found=true
    print_frontmatter "$file" "$label/$(basename -- "$file")"
  done
  $found || $HEY_JSON || framework.console.output::line "No Markdown files in $label."
}

# Whether <file> is switched off: ignore: true in its frontmatter.
is_ignored() {
  framework.helpers.frontmatter::exists "$1" && [ "$(framework.helpers.frontmatter::field "$1" ignore)" = true ]
}

handle() {
  local label="" target
  SCAN_ALL=false
  while [ $# -gt 0 ]; do
    case "$1" in
      --all) SCAN_ALL=true ;;
      -*) framework.console.args::unexpected "$1" ;;
      *)
        [ -z "$label" ] || framework.console.args::invalid "Please give one directory or Markdown file in $DOTHEY_NAME/."
        label="$1"
        ;;
    esac
    shift
  done
  [ -n "$label" ] || framework.console.args::invalid "Please give one directory or Markdown file in $DOTHEY_NAME/."
  while [ "${label%/}" != "$label" ] && [ "$label" != "/" ]; do
    label="${label%/}"
  done
  target=$(framework.helpers.fs::within "$(paths::in_dothey "$label")" "$DOTHEY_ROOT") \
    || framework.console.output::fail "$label is outside $DOTHEY_NAME/."
  if [ -d "$target" ]; then
    if $HEY_JSON; then
      printf '[%s]\n' "$(scan_directory "$target" "$label" | paste -sd ',' -)"
    else
      scan_directory "$target" "$label"
    fi
  elif [ -f "$target" ]; then
    case "$label" in
      *.md) if $HEY_JSON; then printf '[%s]\n' "$(print_frontmatter "$target" "$label")"; else print_frontmatter "$target" "$label"; fi ;;
      *) framework.console.output::fail_as "$EXIT_USAGE" "$label isn't a Markdown file." ;;
    esac
  else
    framework.console.output::fail_as "$EXIT_NOT_FOUND" "$label isn't a directory or Markdown file."
  fi
}
