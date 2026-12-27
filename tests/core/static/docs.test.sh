# shellcheck shell=bash

# Every "<file><TAB><target>" relative link outside code, in <files>.
docs_links() {
  awk '
    FNR == 1 { fence = 0 }
    /^```/ { fence = !fence; next }
    fence { next }
    {
      line = $0
      gsub(/`[^`]*`/, "", line)
      while (match(line, /\]\([^) ]+\)/)) {
        target = substr(line, RSTART + 2, RLENGTH - 3)
        line = substr(line, RSTART + RLENGTH)
        if (target !~ /^[a-z]+:/) print FILENAME "\t" target
      }
    }
  ' "$@"
}

# Every page, from docs/, but for the index.
docs_pages() {
  (cd "$DOCS_DIR" && find . -name '*.md' ! -name index.md | sed 's|^\./||' | LC_ALL=C sort)
}

docs_files() {
  find "$REPOSITORY_DIR/README.md" "$DOCS_DIR" -name '*.md'
}

test_every_link_and_anchor_leads_somewhere() {
  local file target path anchor links broken=""
  links=$(docs_files | while IFS= read -r file; do docs_links "$file"; done)
  assert_not_empty "$links"
  while IFS=$'\t' read -r file target; do
    path="${target%%#*}"
    anchor=""
    [ "$path" = "$target" ] || anchor="${target#*#}"
    [ -n "$path" ] && path="$(dirname -- "$file")/$path" || path="$file"
    if [ ! -e "$path" ]; then
      broken="$broken${file#"$REPOSITORY_DIR"/} links to $target, which doesn't exist"$'\n'
    elif [ -n "$anchor" ] && [ "${path##*.}" = md ] && ! docs_anchors "$path" | grep -xF -- "$anchor" > /dev/null; then
      broken="$broken${file#"$REPOSITORY_DIR"/} links to $target, which has no such heading"$'\n'
    fi
  done <<< "$links"
  assert_empty "$broken"
}

test_the_nav_lists_every_page_once() {
  assert_same "$(docs_pages)" "$(jq -r '.. | objects | select(.dir? and .pages?) | .dir as $dir | .pages[] | $dir + "/" + . + ".md"' "$DOCS_DIR/nav.json" | LC_ALL=C sort)"
}

test_every_page_opens_with_the_title_it_declares() {
  local page title
  while IFS= read -r page; do
    title=$(sed -n '2,/^---$/s/^title: //p' "$DOCS_DIR/$page")
    assert_not_empty "$title"
    assert_same "# $title" "$(grep -m 1 '^# ' "$DOCS_DIR/$page")" "$page"
  done < <(docs_pages)
}
