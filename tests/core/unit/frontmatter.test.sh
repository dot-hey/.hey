# shellcheck shell=bash

# @tags framework records

set_up() {
  project::shared
  FILE="$SCRATCH/doc.md"
}

frontmatter() {
  core 'hey::use framework.helpers.frontmatter; "framework.helpers.frontmatter::$1" "${@:2}"' "$1" "$FILE" "${@:2}"
}

test_update_touches_only_the_block() {
  printf -- '---\nstatus: draft\nmodified: then\n---\n\nstatus: prose stays\n' > "$FILE"
  frontmatter update status accepted modified now
  assert_succeeded
  assert_same $'---\nstatus: accepted\nmodified: now\n---\n\nstatus: prose stays' "$(cat "$FILE")"
}

test_a_field_and_the_body_are_read_apart() {
  printf -- '---\nstatus: draft\n---\n\nstatus: prose\n' > "$FILE"
  frontmatter field status
  assert_same draft "$OUTPUT"
  frontmatter body
  assert_same 'status: prose' "$OUTPUT"
}

test_update_fails_on_a_missing_key_and_changes_nothing() {
  printf -- '---\nstatus: draft\n---\n' > "$FILE"
  cp "$FILE" "$SCRATCH/before"
  frontmatter update modified now
  assert_status 1
  assert_unchanged "$SCRATCH/before" "$FILE"
}

test_record_numbers_are_never_read_as_octal() {
  mkdir "$SCRATCH/records"
  : > "$SCRATCH/records/x008--a.md"
  : > "$SCRATCH/records/x009--b.md"
  core 'hey::use framework.helpers.record; framework.helpers.record::next_number "$1" x' "$SCRATCH/records"
  assert_same 010 "$OUTPUT"
}
