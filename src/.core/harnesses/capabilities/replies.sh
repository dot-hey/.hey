# shellcheck shell=bash

# Replies: dotHey's voice and reply format (.core/REPLIES.md), linked where a
# harness reads its output styles, offered there and never selected for the
# user by link. Setup selects it once, when the harness is first chosen
# (select). Data: .replies, the file it's linked as; .repliesStyle {file,
# key}, where the harness's settings select an output style.

hey::use framework.helpers.json framework.helpers.frontmatter framework.helpers.fs core.harnesses.harness

core.harnesses.capabilities.replies::rows() {
  local path
  path=$(core.harnesses.harness::data "$1" .replies)
  [ -z "$path" ] || printf 'link\t@hey:.core/REPLIES.md\t%s\n' "$path"
}

core.harnesses.capabilities.replies::destinations() {
  core.harnesses.harness::data "$1" .replies
}

core.harnesses.capabilities.replies::scan() {
  local path
  path=$(core.harnesses.harness::data "$1" .replies)
  [ -z "$path" ] || core.harnesses.harness::scan_path replies "$path"
}

# Selects dotHey's style in <id>'s settings, unless they select one already
# or can't be read; the rest of the file stays as written.
core.harnesses.capabilities.replies::select() {
  local id="$1" path key document name
  path=$(core.harnesses.harness::data "$id" .repliesStyle.file) && [ -n "$path" ] || return 0
  key=$(core.harnesses.harness::data "$id" .repliesStyle.key)
  [[ "$key" =~ ^[A-Za-z][A-Za-z0-9]*$ ]] || return 0
  path=$(core.harnesses.harness::project_path "$path") || return 0
  name=$(framework.helpers.frontmatter::field "$CORE_DIR/REPLIES.md" name)
  if [ -f "$path" ]; then
    document=$(cat -- "$path")
    [ -n "$(framework.helpers.json::encoded "$document" .)" ] && [ "$(framework.helpers.json::encoded "$document" ".$key")" = null ] || return 0
    document=$(framework.helpers.json::set "$document" ".$key" "$(framework.helpers.json::string "$name")" --keep-format) || return 0
  else
    document=$(framework.helpers.json::set "{}" ".$key" "$(framework.helpers.json::string "$name")") || return 0
    mkdir -p -- "${path%/*}" || return 0
  fi
  printf '%s\n' "$document" | framework.helpers.fs::write "$path"
}
