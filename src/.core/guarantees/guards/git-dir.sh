# shellcheck shell=bash

# gitDir: nothing reads or changes .git/, by shell or file tool.

GIT_DIR_PATTERN='(^|[^A-Za-z0-9_.-])\.git(/|$|[^A-Za-z0-9_.-])'

core.guarantees.guards.git-dir::check() {
  local path
  ! [[ "$(core.guarantees.dispatch::unquoted "$GUARANTEE_COMMAND")" =~ $GIT_DIR_PATTERN ]] \
    || core.guarantees.dispatch::deny HEY-G-GITDIR || return 1
  while IFS= read -r path; do
    case "$path/" in
      */.git/*) core.guarantees.dispatch::deny HEY-G-GITDIR || return 1 ;;
    esac
  done < <(core.guarantees.dispatch::paths)
}
