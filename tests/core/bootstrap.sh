# shellcheck shell=bash

# Loaded by bashunit once, before any test file. tests/core/run.sh prepares what it
# needs, so the suite only runs through it.

if [ -z "${TESTS_RUN_DIR-}" ]; then
  echo "Please run the tests with: bash tests/core/run.sh" >&2
  exit 1
fi

TESTS_DIR="$PWD/tests/core"
REPOSITORY_DIR="$PWD"
# The repository's one top-level folder that ships the core: its name is
# declared only where upgrade reads it.
for SOURCE_DIR in "$REPOSITORY_DIR"/*/.core/system/bin/hey; do
  SOURCE_DIR="${SOURCE_DIR%/.core/system/bin/hey}"
done
SOURCE_NAME="${SOURCE_DIR##*/}"
# The source as the run found it: every test reads this copy, so an edit made
# while the suite runs can't make a test compare against two versions.
SOURCE_SNAPSHOT="$TESTS_RUN_DIR/source/$SOURCE_NAME"
if [ ! -d "$SOURCE_SNAPSHOT" ]; then
  mkdir -p "${SOURCE_SNAPSHOT%/*}" && cp -a "$SOURCE_DIR" "$SOURCE_SNAPSHOT.partial-$$" \
    && { mv "$SOURCE_SNAPSHOT.partial-$$" "$SOURCE_SNAPSHOT" 2>/dev/null || rm -rf "$SOURCE_SNAPSHOT.partial-$$"; } || exit 1
fi
SOURCE_DIR="$SOURCE_SNAPSHOT"

# The least a supported system has: GNU-only commands fail, and so do bash 4's
# builtins.
PORTABLE_DIR="$TESTS_RUN_DIR/portable"
mkdir -p "$PORTABLE_DIR"
printf '#!/bin/sh\necho "realpath is not portable" >&2\nexit 126\n' > "$PORTABLE_DIR/realpath"
chmod +x "$PORTABLE_DIR/realpath"
printf 'enable -n mapfile readarray 2>/dev/null\n' > "$PORTABLE_DIR/bashenv"

# git for the tests and for the dotHey they run: only on the run's own copies.
SAFE_DIR="$TESTS_RUN_DIR/safe"
mkdir -p "$SAFE_DIR"
cp "$TESTS_DIR/support/git" "$SAFE_DIR/git" && chmod +x "$SAFE_DIR/git" || exit 1
[ -n "${TESTS_GIT-}" ] || TESTS_GIT=$(command -v git)
# And no program that reaches another machine: a test that needs one doubles it.
OFFLINE_PROGRAMS=(curl wget gh ssh scp sftp rsync)
for PROGRAM in "${OFFLINE_PROGRAMS[@]}"; do
  printf '#!/bin/sh\necho "refused, no test reaches another machine: %s" >&2\nexit 1\n' "$PROGRAM" > "$SAFE_DIR/$PROGRAM"
  chmod +x "$SAFE_DIR/$PROGRAM"
done
export TESTS_GIT PATH="$SAFE_DIR:$PATH"
# Each test makes its own home; until then, and if it can't, never the person's.
mkdir -p "$TESTS_RUN_DIR/home"
export HOME="$TESTS_RUN_DIR/home" XDG_CACHE_HOME="$TESTS_RUN_DIR/home/.cache"

for SUPPORT_FILE in once project assertions plugins hooks guarantees docs scenarios; do
  . "$TESTS_DIR/support/$SUPPORT_FILE.sh"
done
