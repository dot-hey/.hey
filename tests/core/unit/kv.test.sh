# shellcheck shell=bash

# @tags framework

set_up() {
  project::shared
  FILE="$SCRATCH/settings.conf"
}

kv() {
  core 'hey::use framework.helpers.kv; "framework.helpers.kv::$1" "${@:2}"' "$1" "$FILE" "${@:2}"
}

test_write_changes_or_adds_a_key_and_leaves_the_rest() {
  printf '# comment\nexport FIRST="one"\nSECOND=two\n' > "$FILE"
  kv write SECOND changed
  kv write THIRD three
  kv value SECOND
  assert_same changed "$OUTPUT"
  kv keys
  assert_same $'FIRST\nSECOND\nTHIRD' "$OUTPUT"
  assert_holds "# comment" "$FILE"
}

test_write_keeps_the_file_private() {
  printf 'A=1\n' > "$FILE"
  chmod 600 "$FILE"
  kv write A 2
  assert_succeeded
  assert_same -rw------- "$(mode_of "$FILE")"
}

test_remove_takes_only_its_key() {
  printf 'FIRST=one\nSECOND=two\n' > "$FILE"
  kv remove FIRST
  assert_succeeded
  assert_same SECOND=two "$(cat "$FILE")"
}

test_a_value_is_never_run() {
  printf 'KEY=$(touch %s/ran)\n' "$SCRATCH" > "$FILE"
  kv value KEY
  assert_succeeded
  assert_contains touch "$OUTPUT"
  assert_absent "$SCRATCH/ran"
}

test_values_read_as_dotenv_libraries_read_them() {
  cat > "$FILE" <<'ENV'
A=plain # note
B="kept # inside" # note
export C='single'
D=
E=a#b
F=first
F=second
# G=commented
ENV
  core 'hey::use framework.helpers.kv
    for key in A B C D E F; do echo "$key=[$(framework.helpers.kv::value "$1" "$key")]"; done
    framework.helpers.kv::value "$1" G || echo unset' "$FILE"
  assert_same 'A=[plain]
B=[kept # inside]
C=[single]
D=[]
E=[a#b]
F=[first]
unset' "$OUTPUT"
}
