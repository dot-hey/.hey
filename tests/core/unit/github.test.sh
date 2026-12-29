# shellcheck shell=bash
# GitHub, through gh first and its API after, both doubled: nothing here
# leaves the machine.

# @tags framework github

TOKEN="hidden-token"
# The issue both doubles know, as dotHey's row for it.
ISSUE_ROW=$'7\tOPEN\ttask\t2026-01-01T00:00:00Z\t2026-01-02T00:00:00Z\tA task'
# Text to print, never words to run.
# shellcheck disable=SC2089
ISSUE_JSON='{"number": 7, "state": "open", "title": "A task", "labels": [{"name": "task"}], "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-02T00:00:00Z"}'

set_up() {
  project::new
  # shellcheck disable=SC2090
  export CALLS="$SCRATCH/calls" ISSUE_ROW ISSUE_JSON GH_IS=ok CURL_HAS=nothing
  : > "$CALLS"
  bashunit::mock gh fake_gh
  bashunit::mock curl fake_curl
  export -f fake_gh fake_curl
}

# gh, as GH_IS says: ok, failing, or logged_out.
fake_gh() {
  printf 'gh as %s: %s\n' "${GH_TOKEN-the login}" "$1 $2" >> "$CALLS"
  if [ "$1 $2" = "auth status" ]; then [ "$GH_IS" != logged_out ]; return; fi
  [ "$GH_IS" = ok ] || { echo "HTTP 404: Not Found (https://api.github.com/repos/acme/repo)" >&2; return 1; }
  case "$1 $2" in
    "issue view") printf '%s\n' "$ISSUE_ROW" ;;
    api*) echo TARBALL ;;
  esac
}

# curl, for a GitHub that has what CURL_HAS says: archive (a public repo's),
# api (what a token may read), or nothing.
fake_curl() {
  local config file="" status_wanted="" url="" who=nobody
  config=$(cat)
  while [ $# -gt 0 ]; do
    case "$1" in
      -o) file="$2"; shift ;;
      -w) status_wanted="$2"; shift ;;
      -X | --data-binary | --max-time | --max-filesize | --proto | --proto-redir | --config) shift ;;
      -*) ;;
      *) url="$1" ;;
    esac
    shift
  done
  [[ "$config" != *"Bearer "* ]] || { who="${config#*Bearer }"; who="${who%%\"*}"; }
  printf 'curl as %s: %s\n' "$who" "$url" >> "$CALLS"
  case "$CURL_HAS $url" in
    "archive https://github.com/"*) echo TARBALL > "$file" ;;
    "api https://api.github.com/"*) printf '%s' "$ISSUE_JSON" > "$file"; [ -z "$status_wanted" ] || printf 200 ;;
    *" https://api.github.com/"*) printf '{"message": "Not Found"}' > "$file"; [ -n "$status_wanted" ] || return 22; printf 404 ;;
    *) return 22 ;;
  esac
}

with_token() {
  printf 'HEY_GH_TOKEN=%s\n' "$TOKEN" > "$PROJECT/.env"
}

github() {
  core 'hey::use framework.integrations.github.service; GITHUB_CLI="${CLI:-gh}"; "framework.integrations.github.service::$1" "${@:2}"' "$@"
}

test_without_a_token_gh_runs_as_its_login() {
  github issue acme/repo 7
  assert_same "$ISSUE_ROW" "$OUTPUT"
  assert_same $'gh as the login: auth status\ngh as the login: issue view' "$(cat "$CALLS")"
}

test_a_token_takes_over_the_login_for_its_own_call_only() {
  with_token
  core 'hey::use framework.integrations.github.service
    framework.integrations.github.service::can_reach acme/repo
    printf "%s" "${GH_TOKEN-none left}"'
  assert_same "none left" "$OUTPUT"
  assert_same "gh as $TOKEN: repo view" "$(cat "$CALLS")"
}

test_a_failing_gh_falls_back_to_the_api_as_the_same_person() {
  with_token
  GH_IS=failing CURL_HAS=api github issue acme/repo 7
  assert_same "$ISSUE_ROW" "$OUTPUT"
  assert_same "gh as $TOKEN: issue view
curl as $TOKEN: https://api.github.com/repos/acme/repo/issues/7" "$(cat "$CALLS")"
}

test_a_missing_gh_leaves_the_token_to_the_api() {
  with_token
  CLI=gh-missing CURL_HAS=api github issue acme/repo 7
  assert_same "$ISSUE_ROW" "$OUTPUT"
  assert_same "curl as $TOKEN: https://api.github.com/repos/acme/repo/issues/7" "$(cat "$CALLS")"
}

test_without_a_token_a_failing_gh_has_no_fallback() {
  GH_IS=failing CURL_HAS=api github issue acme/repo 7
  assert_status 1
  assert_not_contains curl "$(cat "$CALLS")"
}

test_every_route_failing_fails_without_showing_the_token() {
  with_token
  GH_IS=failing github issue acme/repo 7
  assert_status 1
  assert_contains "curl as $TOKEN" "$(cat "$CALLS")"
  assert_not_contains "$TOKEN" "$OUTPUT$ERRORS"
}

test_with_nobody_to_run_as_it_says_what_to_set_up() {
  GH_IS=logged_out github issue acme/repo 7
  assert_status 1
  assert_contains "gh auth login" "$ERRORS"
  assert_contains HEY_GH_TOKEN "$ERRORS"
  CLI=gh-missing github issue acme/repo 7
  assert_status 1
  assert_contains https://cli.github.com "$ERRORS"
}

test_a_download_takes_the_public_archive_as_nobody() {
  CURL_HAS=archive github download acme/repo main "$SCRATCH/plugin.tar.gz"
  assert_succeeded
  assert_same TARBALL "$(cat "$SCRATCH/plugin.tar.gz")"
  assert_same "curl as nobody: https://github.com/acme/repo/archive/main.tar.gz" "$(cat "$CALLS")"
}

test_a_download_with_no_public_archive_goes_through_gh() {
  github download acme/repo main "$SCRATCH/plugin.tar.gz"
  assert_succeeded
  assert_same TARBALL "$(cat "$SCRATCH/plugin.tar.gz")"
  assert_contains "gh as the login: api repos/acme/repo/tarball/main" "$(cat "$CALLS")"
}

test_the_repository_comes_from_the_origin_remote() {
  local url
  git init -q "$PROJECT"
  git -C "$PROJECT" remote add origin https://example.test/none
  github repository_of "$PROJECT"
  assert_succeeded
  assert_empty "$OUTPUT"
  for url in https://github.com/acme/repo.git git@github.com:acme/repo.git ssh://git@github.com/acme/repo; do
    git -C "$PROJECT" remote set-url origin "$url"
    github repository_of "$PROJECT"
    assert_same acme/repo "$OUTPUT" "$url"
  done
}
