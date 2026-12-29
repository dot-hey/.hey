# shellcheck shell=bash

# gitDir: no call is given a path into .git/, by shell or file tool, however
# the path is written. What a program opens on its own isn't seen here, and a
# word that may be no path at all (code, JSON) counts only when it names one
# there is.

hey::use core.guarantees.calls

GIT_DIR_PATTERN='/\.[gG][iI][tT]/'
GIT_DIR_TEXT_PATTERN='[][:space:]"'"'"'(){};|<>=,]'

core.guarantees.guards.git-dir::check() {
  local path
  while IFS= read -r path; do
    core.guarantees.guards.git-dir::allows O "$path" "$path" || { core.guarantees.dispatch::deny HEY-G-GITDIR; return 1; }
  done < <(core.guarantees.calls::files)
  core.guarantees.calls::each_path core.guarantees.guards.git-dir::allows || core.guarantees.dispatch::deny HEY-G-GITDIR
}

core.guarantees.guards.git-dir::allows() {
  local path="$2/" before folder
  [[ "/$path" =~ $GIT_DIR_PATTERN || "/$3/" =~ $GIT_DIR_PATTERN ]] || return 0
  [ "$1" = C ] && [[ "$2" =~ $GIT_DIR_TEXT_PATTERN ]] || return 1
  before="${path%%/.[gG][iI][tT]/*}"
  folder="${path#"$before"/}"
  [ ! -e "$before/${folder%%/*}" ]
}
