# shellcheck shell=bash

# Off for every file: SC1090 and SC1091, as hey::use loads modules by name,
# not by a path shellcheck could follow; SC2034, as globals are set in one
# module and read in another; SC2015 and SC2016, the A && B || C and
# literal-'$' idioms dotHey writes on purpose. Everything else, notes
# included, fails.
LINT_EXCLUSIONS="SC1090,SC1091,SC2034,SC2015,SC2016"
# What the tests do on purpose besides: a variable changed for one run only.
LINT_TEST_EXCLUSIONS="$LINT_EXCLUSIONS,SC2030,SC2031"

# Shellchecks the scripts under <paths> whose content changed since they last
# passed: each one's checksum is kept in the cache <name>, with the rules.
lint() {
  local exclusions="$2" passed="$TESTS_CACHE_DIR/lint-$1" sums="$SCRATCH/sums" changed findings=""
  shift 2
  mkdir -p "$TESTS_CACHE_DIR"
  touch "$passed"
  find "$@" -type f \( -name '*.sh' -o -path '*/bin/*' \) -exec cksum {} + | sed "s/$/ $exclusions/" > "$sums"
  assert_not_empty "$(cat "$sums")"
  changed=$(grep -vxF -f "$passed" "$sums" | sed "s/^[0-9]* [0-9]* //; s/ $exclusions\$//")
  [ -z "$changed" ] || findings=$(tr '\n' '\0' <<< "$changed" | xargs -0 -n 8 -P 2 shellcheck -x -s bash -S info -e "$exclusions" 2>&1)
  assert_empty "$findings"
  [ -n "$findings" ] || cp "$sums" "$passed"
}

set_up() {
  project::scratch
  assert_command_available shellcheck
}

test_dotheys_scripts_pass_shellcheck() {
  # The repository's own files, so the cache of what passed keeps its paths
  lint source "$LINT_EXCLUSIONS" "$REPOSITORY_DIR/$SOURCE_NAME" "$REPOSITORY_DIR/install.sh"
}

test_the_tests_pass_shellcheck() {
  lint tests "$LINT_TEST_EXCLUSIONS" "$TESTS_DIR"
}
