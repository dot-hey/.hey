# shellcheck shell=bash

# @tags framework

set_up() {
  project::shared
}

# Runs framework.helpers.fs::<function> in SCRATCH.
fs() {
  core 'cd "$1"; hey::use framework.helpers.fs; "framework.helpers.fs::$2" "${@:3}"' "$SCRATCH" "$@"
}

test_resolve_follows_links_and_dot_segments() {
  mkdir -p "$SCRATCH/a/b/c" "$SCRATCH/x/y"
  ln -s a/b "$SCRATCH/lb"
  ln -s ../x "$SCRATCH/a/b/c/up"
  ln -s lb "$SCRATCH/chain"
  fs resolve chain/./c//
  assert_same "$SCRATCH/a/b/c" "$OUTPUT"
  fs resolve chain/c/up/../y
  assert_same "$SCRATCH/a/b/y" "$OUTPUT"
  fs resolve missing/deep/../file
  assert_same "$SCRATCH/missing/file" "$OUTPUT"
}

test_resolve_fails_on_a_link_loop() {
  ln -s loop-a "$SCRATCH/loop-b"
  ln -s loop-b "$SCRATCH/loop-a"
  fs resolve loop-a
  assert_status 1
  assert_empty "$OUTPUT"
}

test_relative_walks_up_and_down() {
  mkdir -p "$SCRATCH/a/b" "$SCRATCH/c"
  fs relative "$SCRATCH/c/file" "$SCRATCH/a/b"
  assert_same ../../c/file "$OUTPUT"
  fs relative "$SCRATCH/a" "$SCRATCH/a"
  assert_same . "$OUTPUT"
  fs relative "$SCRATCH/a/b" "$SCRATCH"
  assert_same a/b "$OUTPUT"
}

test_within_refuses_what_leads_outside() {
  ln -s / "$SCRATCH/root-link"
  fs within inside/file "$SCRATCH"
  assert_same "$SCRATCH/inside/file" "$OUTPUT"
  fs within ../outside "$SCRATCH"
  assert_status 1
  fs within root-link/etc "$SCRATCH"
  assert_status 1
}

test_path_patterns_take_a_path_a_folder_its_contents_or_a_start() {
  local path pattern expected
  core 'hey::use framework.helpers.fs
    while IFS="|" read -r path pattern _; do
      framework.helpers.fs::pattern_matches "$path" "$pattern" && echo "$path|$pattern|yes" || echo "$path|$pattern|no"
    done <<< "$1"' "$(pattern_cases)"
  assert_same "$(pattern_cases)" "$OUTPUT"
}

pattern_cases() {
  cat <<'CASES'
docs|docs|yes
docs/a.md|docs|no
docs|docs/|yes
docs/a.md|docs/|yes
docsx|docs/|no
docs|docs/*|no
docs/a.md|docs/*|yes
docs/deep/a.md|docs/*|yes
@plugin:acme.w:x|@plugin:acme.w:*|yes
@plugin:acme.x:x|@plugin:acme.w:*|no
CASES
}

test_a_pattern_says_its_kind_and_the_path_it_is_about() {
  core 'hey::use framework.helpers.fs
    for pattern in docs docs/ "docs/*" "do*"; do
      echo "$(framework.helpers.fs::pattern_kind "$pattern") $(framework.helpers.fs::pattern_path "$pattern")"
    done'
  assert_same $'path docs\nfolder docs\ncontents docs\nstart do' "$OUTPUT"
}
