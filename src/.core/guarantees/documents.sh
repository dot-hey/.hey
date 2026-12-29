# shellcheck shell=bash

# The parts of the project's settings files only the person changes: the
# guards in hey.json (guards), and dotHey's entries in the harness's settings,
# with the switch that would turn them off (hooks). The rest of those files is
# free to change.

hey::use framework.helpers.json framework.helpers.fs framework.helpers.text core.guarantees.protection

# A hook of dotHey's, by what it runs.
DOCUMENTS_MARK="hooks:run"

# Each protected file there is or may be, one path per line.
core.guarantees.documents::files() {
  printf '%s\n' "$SETTINGS_FILE"
  [ -z "$GUARANTEE_SETTINGS_FILES" ] || printf '%s\n' "$GUARANTEE_SETTINGS_FILES"
}

# What is protected in the file at <real path>: guards, hooks, or nothing.
core.guarantees.documents::kind() {
  local file real
  while IFS= read -r file; do
    framework.helpers.fs::resolve_to real "$file" || continue
    [ "$real" = "$1" ] || continue
    if [ "$file" = "$SETTINGS_FILE" ]; then printf 'guards\n'; else printf 'hooks\n'; fi
    return 0
  done < <(core.guarantees.documents::files)
}

core.guarantees.documents::code() {
  if [ "$1" = guards ]; then printf 'HEY-G-GUARDS\n'; else printf 'HEY-G-CORE\n'; fi
}

# dotHey's hook groups in <document>, each as "<event>\t<group>".
core.guarantees.documents::entries() {
  local event
  [[ "$1" == *"$DOCUMENTS_MARK"* ]] || return 0
  while IFS= read -r event; do
    framework.helpers.json::encoded "$1" ".hooks[\"$event\"][]" | grep -F -- "$DOCUMENTS_MARK" | sed "s/^/$event"$'\t/' || true
  done < <(framework.helpers.json::keys "$1" .hooks | grep -E '^[A-Za-z]+$')
}

core.guarantees.documents::is_off() {
  [ "$(framework.helpers.json::values "$1" .disableAllHooks)" = true ]
}

# Whether <after> keeps what's protected in <before>.
core.guarantees.documents::keeps() {
  local kind="$1" before="$2" after="$3" entry entries
  [ "$before" != "$after" ] || return 0
  if [ "$kind" = guards ]; then
    [ -z "$before" ] || [ "$(framework.helpers.json::encoded "${after:-null}" .guards)" = "$(framework.helpers.json::encoded "$before" .guards)" ]
    return
  fi
  ! core.guarantees.documents::is_off "$after" || core.guarantees.documents::is_off "$before" || return 1
  entries=$(core.guarantees.documents::entries "$after")
  while IFS= read -r entry; do
    [ -z "$entry" ] || [[ $'\n'"$entries"$'\n' == *$'\n'"$entry"$'\n'* ]] || return 1
  done < <(core.guarantees.documents::entries "$before")
}

# <after> with what's protected as it is in <before>, the rest as written;
# <before> itself when <after> can't be read.
core.guarantees.documents::mended() {
  local kind="$1" before="$2" after="$3" event groups kept
  [ -n "$after" ] && [ -n "$(framework.helpers.json::encoded "$after" .)" ] || { printf '%s\n' "$before"; return 0; }
  if [ "$kind" = guards ]; then
    kept=$(framework.helpers.json::encoded "$before" .guards)
    if [ "$kept" = null ]; then
      framework.helpers.json::delete "$after" .guards --keep-format
    else
      framework.helpers.json::set "$after" .guards "$(framework.helpers.json::pretty "$kept")" --keep-format
    fi
    return
  fi
  if core.guarantees.documents::is_off "$after" && ! core.guarantees.documents::is_off "$before"; then
    after=$(framework.helpers.json::delete "$after" .disableAllHooks --keep-format) || return 1
  fi
  kept=$(core.guarantees.documents::entries "$before")
  [ -z "$kept" ] || [ "$(framework.helpers.json::encoded "$after" .hooks | cut -c1)" = "{" ] \
    || after=$(framework.helpers.json::set "$after" .hooks '{}' --keep-format) || return 1
  while IFS= read -r event; do
    [ -n "$event" ] || continue
    groups=$({
      framework.helpers.json::encoded "$after" ".hooks[\"$event\"][]" | grep -vF -- "$DOCUMENTS_MARK" || true
      printf '%s\n' "$kept" | sed -n "s/^$event"$'\t//p'
    } | paste -sd, -)
    after=$(framework.helpers.json::set "$after" ".hooks.$event" "$(framework.helpers.json::pretty "[$groups]")" --keep-format) || return 1
  done < <(printf '%s\n' "$kept" | cut -f 1 | sort -u)
  printf '%s\n' "$after"
}

# Every protected file against how it was: what a call changed without right
# is put back, unless it came with a commit. Prints each file put back.
core.guarantees.documents::settle() {
  local file kind before after mended
  while IFS= read -r file; do
    ! core.guarantees.protection::same_document "$file" || continue
    kind=$([ "$file" = "$SETTINGS_FILE" ] && printf guards || printf hooks)
    before=$(core.guarantees.protection::document "$file")
    after=$(cat -- "$file" 2>/dev/null) || after=""
    if ! core.guarantees.documents::keeps "$kind" "$before" "$after" && ! core.guarantees.protection::is_committed "$file"; then
      core.guarantees.protection::set_aside "$file"
      mended=$(core.guarantees.documents::mended "$kind" "$before" "$after") || mended="$before"
      printf '%s\n' "$mended" | framework.helpers.fs::write "$file" || return 1
      hey::relative "$file"
    fi
    core.guarantees.protection::keep_document "$file"
  done < <(core.guarantees.documents::files)
}
