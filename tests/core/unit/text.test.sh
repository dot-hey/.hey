# shellcheck shell=bash

# @tags framework

set_up() {
  project::shared
}

text() {
  core 'hey::use framework.helpers.text; "framework.helpers.text::$1" "${@:2}"' "$@"
}

test_slug_keeps_letters_and_digits_joined_by_hyphens() {
  text slug '  Hello, World! '
  assert_same hello-world "$OUTPUT"
}

test_slug_stops_within_its_limit() {
  text slug 'abc def ghi' 4
  assert_same abc "$OUTPUT"
}

# 1, 2, 3, and 4 bytes long.
test_character_encodes_every_utf8_length() {
  core 'hey::use framework.helpers.text; for codepoint in 65 233 8364 128512; do framework.helpers.text::character "$codepoint"; done'
  assert_same 'Aé€😀' "$OUTPUT"
}

test_width_counts_a_wide_character_as_two() {
  core 'hey::use framework.helpers.text; framework.helpers.text::use_utf8_locale; framework.helpers.text::width "😀a"'
  assert_same 3 "$OUTPUT"
}
