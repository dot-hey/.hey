# shellcheck shell=bash

# @tags f003 release

set_up() {
  project::new
  EXPORT="$SCRATCH/export"
  mkdir "$EXPORT"
}

# The release service's <function>, on the export.
release() {
  core 'hey::use core.modules.release.service; RELEASE_DESTINATION="$1"; "core.modules.release.service::$2" "${@:3}"' "$EXPORT" "$@"
}

# The project as a repository shipping tracked.txt, with .hey/, hey, build/,
# and .env ignored.
release_repository() {
  printf 'tracked\n' > "$PROJECT/tracked.txt"
  printf '.hey/\nhey\nbuild/\n.env\n' > "$PROJECT/.gitignore"
  commit_all "$PROJECT" > /dev/null
}

# --- Its settings

test_a_release_needs_its_settings() {
  git init -q "$PROJECT"
  hey release:create 1.0.0
  assert_status 1
  assert_contains release. "$ERRORS"
}

test_a_remote_is_an_https_address_of_its_own_without_credentials() {
  local address
  hey release:token nowhere
  assert_status 1
  for address in https://github.com/_USER_/_REPO_.git https://user:hidden@github.com/acme/repo.git; do
    settings "\"release\": {\"remotes\": {\"github\": \"$address\"}}"
    hey release:token github
    assert_status 1 "$address"
  done
  # With a good one, only a person is missing
  settings '"release": {"remotes": {"github": "https://github.com/acme/repo.git"}}'
  hey release:token github
  assert_status 5
}

# --- What's left out

test_an_exclusion_must_stay_in_the_project_and_out_of_secrets() {
  local entry
  release_repository
  : > "$PROJECT/.env"
  for entry in ../outside '!.env' '!tracked.txt' 'track*'; do
    settings "\"release\": {\"exclude\": [\"$entry\"]}"
    release read_exclusions
    assert_status 1 "$entry"
    assert_contains "${entry#!}" "$ERRORS"
  done
}

test_exclusions_name_what_is_left_out_and_what_is_copied_in() {
  release_repository
  mkdir "$PROJECT/build"
  : > "$PROJECT/build/out"
  settings '"release": {"exclude": "@env:RELEASE_EXCLUDE"}'
  printf 'RELEASE_EXCLUDE=["!build", ".gitignore"]\n' > "$PROJECT/.env"
  core 'hey::use core.modules.release.service; core.modules.release.service::read_exclusions
    echo "copied: ${RELEASE_COPIED[*]}"; echo "excluded: ${RELEASE_EXCLUDED[*]}"'
  assert_same $'copied: build\nexcluded: .gitignore' "$OUTPUT"
}

test_only_an_exclusion_that_matches_nothing_is_warned_about() {
  release_repository
  mkdir "$PROJECT/build"
  settings '"release": {"exclude": ["tracked.txt", "build", ".env", "typo.txt"]}'
  core 'hey::use core.modules.release.service; core.modules.release.service::read_exclusions; printf "%s\n" "${RELEASE_WARNINGS[@]}"'
  assert_line_count 1 "$OUTPUT"
  assert_contains typo.txt "$OUTPUT"
}

# Whether the project is clean where it ships.
ships_clean() {
  core 'hey::use core.modules.release.service; core.modules.release.service::read_exclusions
    core.modules.release.service::ships_clean && echo clean || echo "not clean"'
}

test_only_changes_to_what_ships_stop_a_release() {
  release_repository
  printf 'other\n' > "$PROJECT/other.txt"
  commit_all "$PROJECT" other > /dev/null
  settings '"release": {"exclude": ["other.txt", "scratch"]}'
  printf 'edited\n' > "$PROJECT/other.txt"
  mkdir "$PROJECT/scratch"
  : > "$PROJECT/scratch/untracked"
  ships_clean
  assert_same clean "$OUTPUT"
  : > "$PROJECT/untracked-shipped"
  ships_clean
  assert_same "not clean" "$OUTPUT"
  rm "$PROJECT/untracked-shipped"
  printf 'edited\n' > "$PROJECT/tracked.txt"
  ships_clean
  assert_same "not clean" "$OUTPUT"
}

# --- Secrets

test_a_secret_in_the_export_stops_it_without_being_shown() {
  local line secret
  secret=$(fake_secret 9)
  while IFS= read -r line; do
    printf '%s\n' "$line" > "$EXPORT/config.txt"
    release scan_secrets
    assert_status 1 "$line"
    assert_contains config.txt:1 "$ERRORS"
    assert_not_contains "$secret" "$OUTPUT$ERRORS"
  done <<CASES
token=ghp_$secret
STRIPE_API_KEY=$secret
  "client_secret": "$secret",
db_password: $secret
xoxb-$secret
glpat-$secret
CASES
}

test_what_only_looks_like_a_secret_ships() {
  cat > "$EXPORT/config.txt" <<LINES
nothing to see
GH_TOKEN=
TOKEN=short
token = os.environ["TOKEN"]
api_key=\${API_KEY}
SECRET=$(fake_secret) # dothey:not-a-secret
TOKEN_PREFIX="HEY_RELEASE_TOKEN_"
# settings and secrets: HEY_ACME_WIDGETS__ for
HEY_GH_TOKEN=from-environment
LINES
  release scan_secrets
  assert_succeeded
}

# --- The version it's stamped with

test_the_version_is_written_where_the_settings_say() {
  mkdir "$EXPORT/kit"
  printf '{"state": {"version": "", "commit": ""}}\n' > "$EXPORT/kit/hey.json"
  settings '"release": {"versionFiles": {"kit/hey.json": "state.version"}}'
  release stamp_version 1.2.0
  assert_succeeded
  assert_same '{"version":"1.2.0","commit":""}' "$(json_in .state "$EXPORT/kit/hey.json")"
}

test_a_version_file_missing_from_the_release_stops_it() {
  settings '"release": {"versionFiles": {"kit/hey.json": "state.version"}}'
  release stamp_version 1.2.0
  assert_status 1
  assert_contains kit/hey.json "$ERRORS"
}

test_a_version_is_never_written_outside_the_release() {
  printf '{"state": {}}\n' > "$SCRATCH/outside.json"
  settings '"release": {"versionFiles": {"../outside.json": "state.version"}}'
  release stamp_version 1.2.0
  assert_status 1
  assert_same '{"state": {}}' "$(cat "$SCRATCH/outside.json")"
}

# --- Its author

test_the_commit_and_tag_are_the_authors_whatever_the_environment_says() {
  bashunit::skip_unless_command ssh-keygen ssh-agent
  local author="Rel Author <rel@example.test>"
  # The agent's socket goes in here, and a socket's path has to be short
  TMPDIR=$(mktemp -d "$TESTS_RUN_DIR/XXXXXX")
  release_repository
  mkdir -p "$HOME/.ssh"
  ssh-keygen -q -t ed25519 -N '' -C release -f "$HOME/.ssh/release"
  # Where the temporary folder has an ACL, new files are open to its group
  chmod 600 "$HOME/.ssh/release"
  GIT_COMMITTER_NAME=Other GIT_COMMITTER_EMAIL=other@example.test GIT_AUTHOR_EMAIL=other@example.test core '
    hey::use core.modules.release.service
    RELEASE_PROJECT="$1" RELEASE_DESTINATION="$2" RELEASE_SIGNING_NAME=release RELEASE_COPIED=()
    RELEASE_AUTHOR_NAME="Rel Author" RELEASE_AUTHOR_EMAIL=rel@example.test
    core.modules.release.service::check_signing_identity
    core.modules.release.service::prepare_repository main v1.0.0
    core.modules.release.service::configure_signing
    core.modules.release.service::start_agent
    echo shipped > "$2/tracked.txt"
    core.modules.release.service::commit v1.0.0
    core.modules.release.service::stop_agent' "$PROJECT" "$EXPORT"
  assert_succeeded
  assert_same "$author $author" "$(git -C "$EXPORT" log -1 --format='%an <%ae> %cn <%ce>')"
  assert_same "$author" "$(git -C "$EXPORT" for-each-ref --format='%(taggername) %(taggeremail)' refs/tags/v1.0.0)"
}
