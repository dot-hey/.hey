# shellcheck shell=bash

DOCS_DIR="$REPOSITORY_DIR/docs"

# The anchors of <file>'s headings, as GitHub makes them, one per line.
docs_anchors() {
  awk '/^```/ { fence = !fence; next } !fence && /^#+ / { sub(/^#+ /, ""); print }' "$1" \
    | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9 _-]//g; s/ /-/g'
}

# <file> exists and, when <anchor> isn't empty, has that heading.
assert_docs_target() {
  assert_file_exists "$1"
  [ -z "$2" ] || assert_contains " $2 " " $(docs_anchors "$1" | joined) "
}
