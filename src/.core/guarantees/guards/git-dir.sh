# shellcheck shell=bash

# gitDir: no call is given a path into .git/, by shell or file tool, however
# the path is written. What a program opens on its own isn't seen here.

hey::use core.guarantees.calls

GIT_DIR_PATTERN='/\.[gG][iI][tT]/'

core.guarantees.guards.git-dir::check() {
  local path
  while IFS= read -r path; do
    core.guarantees.guards.git-dir::allows C "$path" "$path" || { core.guarantees.dispatch::deny HEY-G-GITDIR; return 1; }
  done < <(core.guarantees.calls::files)
  core.guarantees.calls::each_path core.guarantees.guards.git-dir::allows || core.guarantees.dispatch::deny HEY-G-GITDIR
}

core.guarantees.guards.git-dir::allows() {
  ! [[ "/$2/" =~ $GIT_DIR_PATTERN || "/$3/" =~ $GIT_DIR_PATTERN ]]
}
