# shellcheck shell=bash

# @tags framework

# dotHey reads and writes JSON with jq, or without it through its own reader,
# which must give the same: jq itself says here what's right.

DOCUMENT='{"model":{"name":"Opus \"4\" é 😀"},"n":12.5,"t":true,"f":false,"z":null,"items":[1,{"x":"y"},[2,3]],"empty":{},"deep":{"a":{"b":[{"c":"found"}]}},"esc":"a\\b\/c\td\u0001\u007f","dup":{"b":1,"a":2,"b":3},"nums":[0,-3,0.5],"sp" : [ ] , "a b":{"c":[1,2,3]}}'

set_up() {
  project::shared
}

# framework.helpers.json::<function>.
json_helper() {
  core 'hey::use framework.helpers.json; "framework.helpers.json::$1" "${@:2}"' "$@"
}

test_the_reader_selects_what_jq_selects() {
  local path expected="" paths=(. .model.name .n .t .f .z '.items[1].x' '.items[2][1]' '.items[-1]' '.items[-4]' .items .empty
    '.deep.a.b[0].c' .esc .dup .dup.b .nums .sp '."a b".c[-1]' '.["a b"]["c"][0]' .missing '.items[9]' '.model.name.x')
  for path in "${paths[@]}"; do
    expected="$expected$path=$(printf '%s' "$DOCUMENT" | jq -rc "$path // empty" 2>/dev/null)"$'\n'
  done
  core 'hey::use framework.helpers.json
    for path in "${@:2}"; do echo "$path=$(framework.helpers.json::read_values "$1" "$path")"; done' "$DOCUMENT" "${paths[@]}"
  assert_same "${expected%$'\n'}" "$OUTPUT"
}

# Several values at once, as a hook reads its event: what values gives for each
# path, with jq and without it.
test_several_values_are_read_at_once_as_one_by_one() {
  local reader path expected="" paths=(.model.name .n .t .f .z .items .esc .missing .model.name.x '."a b".c[-1]' .empty)
  for path in "${paths[@]}"; do
    expected="${expected}[$(printf '%s' "$DOCUMENT" | jq -rc "($path)? // empty")]"
  done
  for reader in 'true' 'command() { [ "$2" != jq ] && builtin command "$@"; }'; do
    core "$reader"'
      hey::use framework.helpers.json
      framework.helpers.json::values_to found "$1" "${@:2}"
      printf "[%s]" "${found[@]}"' "$DOCUMENT" "${paths[@]}"
    assert_same "$expected" "$OUTPUT" "$reader"
  done
}

test_several_values_of_bad_json_are_none() {
  local reader
  for reader in 'true' 'command() { [ "$2" != jq ] && builtin command "$@"; }'; do
    core "$reader"'
      hey::use framework.helpers.json
      framework.helpers.json::values_to found "$1" .a .b || echo "refused ${#found[@]}"' '{"a": 1'
    assert_same "refused 0" "$OUTPUT" "$reader"
  done
}

# Values are told apart by null characters: one inside must not make two.
test_a_null_character_never_moves_the_values_after_it() {
  core 'hey::use framework.helpers.json
    framework.helpers.json::values_to found "$1" .a .b
    printf "[%s]" "${found[@]}"' '{"a":"x\u0000y","b":"z"}'
  assert_same "[xy][z]" "$OUTPUT"
}

# Apart from jq's, as its versions print these differently.
test_the_reader_takes_every_number_jq_takes() {
  json_helper read_values '[1e2,-3e2,0.0000001,10e-1,0e5,-0.0,.5,1.,+1,1.000e-3,Infinity,nan]' .
  assert_same '[1E+2,-3E+2,1E-7,1.0,0E+5,-0.0,0.5,1,1,0.001000,1.7976931348623157e+308,null]' "$OUTPUT"
}

test_the_reader_mends_a_lone_low_surrogate() {
  json_helper read_values '{"bad":"x\udc00y"}' .bad
  assert_same 'x�y' "$OUTPUT"
}

test_the_reader_gives_nothing_for_a_path_it_cannot_read() {
  core 'hey::use framework.helpers.json; for path in .. "[0]" .a-b; do framework.helpers.json::read_values "$1" "$path"; done' "$DOCUMENT"
  assert_empty "$OUTPUT"
}

test_the_reader_reads_a_stream_up_to_what_is_broken() {
  json_helper read_values '{"a":1} {"a":2} [' .a
  assert_same $'1\n2' "$OUTPUT"
}

test_the_reader_gives_nothing_for_a_broken_text() {
  core 'hey::use framework.helpers.json
    for document in "{\"a\":\"x" $'\''{"a":"tab\there"}'\'' "{\"a\":\"\\ud800\"}"; do framework.helpers.json::read_values "$document" .a; done'
  assert_empty "$OUTPUT"
}

test_the_writer_quotes_as_jq_does() {
  local text
  for text in 'plain' 'q"uo\te' $'line\nbreak\ttab' $'ctl\001\037\177\b\f\r' 'é😀' $'\355\240\200|' ''; do
    json_helper write_string "$text"
    assert_same "$(printf '%s' "$text" | jq -Rs .)" "$OUTPUT"
  done
}

test_set_and_delete_print_what_jq_prints() {
  local path document='{"a":{"b":[1,{"c":[]}],"e":{}},"s":"x"}'
  for path in .a.b .x.y '.a.b[5]' .s; do
    json_helper read "$document" "$path" set '{"z":[true]}'
    assert_same "$(printf '%s' "$document" | jq "$path = {\"z\":[true]}")" "$OUTPUT"
    json_helper read "$document" "$path" delete
    assert_same "$(printf '%s' "$document" | jq "del($path)")" "$OUTPUT"
  done
}

test_set_refuses_a_member_of_a_text() {
  json_helper read '{"s":"x"}' .s.x set 1
  assert_status 5
  assert_empty "$OUTPUT"
}

LAID_OUT='{
  "a":   [1,  2],
  "b": {"x": 1},
  "c": {}
}'

test_keeping_the_format_edits_only_the_member() {
  json_helper set "$LAID_OUT" .b.y '[3]' --keep-format
  assert_same '{
  "a":   [1,  2],
  "b": {"x": 1, "y": [3]},
  "c": {}
}' "$OUTPUT"
  json_helper set "$LAID_OUT" .c.k 1 --keep-format
  assert_same '{
  "a":   [1,  2],
  "b": {"x": 1},
  "c": {
    "k": 1
  }
}' "$OUTPUT"
}

test_keeping_the_format_cuts_only_the_member() {
  json_helper delete "$LAID_OUT" .b --keep-format
  assert_same '{
  "a":   [1,  2],
  "c": {}
}' "$OUTPUT"
  json_helper delete "$LAID_OUT" .a --keep-format
  assert_same '{
  "b": {"x": 1},
  "c": {}
}' "$OUTPUT"
}

TWICE='{
  "other": {"k": 1, "k": 2},
  "links": {
    "@a": [
      "one"
    ],
    "@b": ["x"],
    "@a": ["two", "one"],
    "append": {"@c": ["1"]},
    "append": {"@d": ["2"]}
  }
}'

test_keys_defined_twice_are_found() {
  json_helper duplicate_keys "$TWICE"
  assert_same $'other\tk\nlinks\t@a\nlinks\tappend' "$OUTPUT"
}

test_keys_defined_twice_are_merged_in_place() {
  json_helper merge_duplicates "$TWICE" links
  assert_same '{
  "other": {"k": 1, "k": 2},
  "links": {
    "@a": [
      "one",
      "two"
    ],
    "@b": ["x"],
    "append": {"@c":["1"],"@d":["2"]}
  }
}' "$OUTPUT"
}

test_two_different_texts_are_not_merged() {
  json_helper merge_duplicates '{"links": {"k": "a", "k": "b"}}' links
  assert_status 1
  assert_empty "$OUTPUT"
}
