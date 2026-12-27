# shellcheck shell=bash
# Every command's help, read in one run: what holds for one holds for all.

set_up() {
  project::shared
}

# For every command of dotHey's: its help page in <place>/<name>, the docs it
# links in <place>/docs, and its name in <place>/listed unless it's hidden.
help_pages() {
  project::shared
  given core 'paths::read_flags
    kernel::core_commands > "$1/commands"
    while IFS="|" read -r name file; do (
      HEY_COMMAND="$name"; . "$file"
      { usage; kernel::docs_section "$file"; } | framework.console.output::help > "$1/$name"
      kernel::docs "$file" >> "$1/docs"
      kernel::is_hidden "$file" || echo "$name" >> "$1/listed"
    ) || { echo "$name failed" >&2; exit 1; }; done < "$1/commands"' "$1"
  assert_empty "$ERRORS"
}

test_every_command_answers_help_and_the_listed_ones_fit_a_terminal() {
  once help_pages help_pages
  assert_not_empty "$(cat "$ONCE/listed")"
  assert_empty "$(cd "$ONCE" && cut -d '|' -f 1 commands | xargs grep -L '^Usage:')"
  assert_empty "$(cd "$ONCE" && xargs awk 'length($0) > 80 { print FILENAME ": " $0 }' < listed)"
}

test_every_help_links_docs_that_exist() {
  local url target
  once help_pages help_pages
  assert_not_empty "$(cat "$ONCE/docs")"
  while IFS= read -r url; do
    target="${url#*/blob/main/docs/}"
    case "$target" in *'#'*) ;; *) target="$target#" ;; esac
    assert_docs_target "$DOCS_DIR/${target%%#*}" "${target#*#}"
  done < <(sort -u "$ONCE/docs")
}

# The entries of a help page's <section>, those whose line fits <pattern>.
entries_in() {
  awk -v title="$1:" -v pattern="$2" '$0 == title { on = 1; next } /^[A-Z][^:]*:$/ { on = 0 } on && $0 ~ pattern { n++ } END { print n + 0 }' <<< "$3"
}

test_json_help_says_what_the_page_says() {
  local name page document
  for name in link setup tasks:update plugins:add; do
    hey help "$name"
    page="$OUTPUT"
    hey help "$name" --json
    document="$OUTPUT"
    assert_same "$name" "$(json .name "$document")"
    assert_not_empty "$(json .about "$document")"
    assert_same "$(entries_in Notes '^  - ' "$page")" "$(json '.notes | length' "$document")" "$name's notes"
    assert_same "$(entries_in Options '^  [^ ]' "$page")" "$(json '.options | length' "$document")" "$name's options"
    assert_contains "$(json .docs "$document")" "$page"
  done
}

test_docs_links_stay_on_main_whatever_is_installed() {
  local commit="4d342b097ba4acf1850d6caab9d63a52cea45457"
  project::new
  edit_settings ".state.commit = \"$commit\""
  hey link --help
  assert_succeeded
  assert_contains /blob/main/docs/configuration/linking.md "$OUTPUT"
  assert_not_contains "${commit:0:7}" "$OUTPUT"
}
