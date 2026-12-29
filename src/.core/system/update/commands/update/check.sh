# shellcheck shell=bash

DESCRIPTION="Check whether a newer dotHey is out."
DOCS="maintenance/updating"
JSON=true

hey::use framework.helpers.fs framework.console.output core.system.update.service

usage() {
  cat <<EOF
Asks $UPDATE_REPOSITORY_URL ($UPDATE_BRANCH) for its latest dotHey
and compares it with the one installed. Changes nothing. bash hey update
reaches the remote the same way, and the status panel runs it every hour.

Usage:
  bash hey update:check [--json]

Options:
  --json       Print {"installed": {"version", "commit"}, "latest":
               {"version", "commit"}, "isNewer"}; a version or commit that
               isn't known is null.
  -h, --help   Show this help.
EOF
}

handle() {
  [ $# -eq 0 ] || framework.console.output::fail_as "$EXIT_USAGE" "update:check takes no arguments."
  command -v git >/dev/null || framework.console.output::fail_as "$EXIT_PRECONDITION" "Checking for updates needs git, which isn't installed here."
  FS_TEMP_FALLBACK="$DOTHEY_ROOT/$HEY_TEMP_DIR"
  framework.helpers.fs::make_temp_dir UPDATE_WORKSPACE || framework.console.output::fail "Couldn't create a temporary directory; please check free space and \$TMPDIR."
  UPDATE_REPOSITORY="$UPDATE_WORKSPACE/repository"
  core.system.update.service::latest "" >/dev/null 2>&1 || framework.console.output::fail "Couldn't read the latest dotHey from $UPDATE_REPOSITORY_URL."
  if $HEY_JSON; then
    core.system.update.service::check_json
  elif [ "$(core.system.update.service::installed_commit)" = "$UPDATE_LATEST_COMMIT" ]; then
    framework.console.output::success "$(framework.console.output::bold dotHey) is up to date ($(core.system.update.service::latest_name))"
  else
    framework.console.output::line "A new dotHey is available: $(core.system.update.service::summary "$UPDATE_LATEST_COMMIT")."
    framework.console.output::next "Run bash hey update to install it."
  fi
}
