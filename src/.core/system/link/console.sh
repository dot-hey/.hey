# shellcheck shell=bash

hey::use framework.console.args framework.console.output framework.console.prompt core.harnesses.harness framework.helpers.json framework.helpers.text core.system.link.service

LINK_VERBOSE=false

# An edit of the links in hey.json.
core.system.link.console::map_entry() {
  case "$1" in
    remove*) framework.console.output::entry red "$UI_MARK_REMOVED" "$(hey::relative "$SETTINGS_FILE")" "$1" ;;
    *) framework.console.output::entry green "$UI_MARK_ADDED" "$(hey::relative "$SETTINGS_FILE")" "$1" ;;
  esac
}

# The changes to show, one per line: <kind>, <path>, and <note>, which only
# --verbose shows (but a replacement's). The kinds, in the order they show:
# 1 added, 2 linked again, 3 edited, 4 replaced, 5 removed, 6 taken, 7 as it is.
core.system.link.console::plan_rows() {
  local index path origin kind
  [ ${#LINK_MAP_NOTES[@]} -eq 0 ] || core.system.link.console::row 3 "$(hey::relative "$SETTINGS_FILE")"
  for index in ${LINK_HOOK_PATHS[@]+"${!LINK_HOOK_PATHS[@]}"}; do
    path="${LINK_HOOK_PATHS[$index]}"
    kind=3
    [ -e "$path" ] || kind=1
    core.system.link.console::row "$kind" "$(hey::relative "$path")" "dotHey's hooks and ask rules"
  done
  for path in ${LINK_MOD_PATHS[@]+"${LINK_MOD_PATHS[@]}"}; do
    core.system.link.console::row 1 "$(hey::relative "$path")"
  done
  for path in ${LINK_MOD_PRUNES[@]+"${LINK_MOD_PRUNES[@]}"}; do
    core.system.link.console::row 5 "$(hey::relative "$path")"
  done
  case "$(core.system.link.service::user_state)" in
    create) core.system.link.console::row 1 "$DOTHEY_NAME/USER.md" ;;
    existing) core.system.link.console::row 7 "$DOTHEY_NAME/USER.md" ;;
  esac
  for index in ${LINK_ACTIONS[@]+"${!LINK_ACTIONS[@]}"}; do
    origin="from $(hey::relative "${LINK_ORIGINS[$index]}")"
    core.system.link.console::link_row "${LINK_ACTIONS[$index]}" "${LINK_LABELS[$index]}" "$origin"
  done
  for index in ${LINK_APPEND_ACTIONS[@]+"${!LINK_APPEND_ACTIONS[@]}"}; do
    path="${LINK_APPEND_LABELS[$index]}"
    case "${LINK_APPEND_ACTIONS[$index]}" in
      append)
        kind=3
        [ -e "$BASE/$path" ] || kind=1
        core.system.link.console::row "$kind" "$path" "section of ${LINK_APPEND_MARKERS[$index]}"
        ;;
      unappend) core.system.link.console::row 3 "$path" "without the section of ${LINK_APPEND_MARKERS[$index]}" ;;
      create) core.system.link.console::row 1 "$path" "from $(hey::relative "${LINK_APPEND_ORIGINS[$index]}")" ;;
      appended | exists) core.system.link.console::row 7 "$path" ;;
    esac
  done
}

core.system.link.console::row() {
  printf '%s\t%s\t%s\n' "$1" "$2" "${3-}"
}

core.system.link.console::link_row() {
  local label="$2" origin="$3"
  case "$1" in
    link) core.system.link.console::row 1 "$label" "$origin" ;;
    move) core.system.link.console::row 2 "$label" "$origin" ;;
    relink) core.system.link.console::row 4 "$label" "a link of yours" ;;
    backup) core.system.link.console::row 4 "$label" "yours is kept as a backup" ;;
    prune | unlink) core.system.link.console::row 5 "$label" ;;
    skip) core.system.link.console::row 6 "$label" "already exists" ;;
    ok) core.system.link.console::row 7 "$label" ;;
  esac
}

# The rows on stdin as they show: links and removals in the same folder count
# as one, while what is edited or replaced is always named. With <verbose>,
# every path is, and what stays as it is shows too.
core.system.link.console::folded() {
  awk -F "$LINK_TAB" -v OFS="$LINK_TAB" -v verbose="$1" '
    verbose == "true" { print; next }
    $1 >= 6 { next }
    $1 == 4 { print; next }
    {
      folder = $2
      if ($1 == 3 || !sub(/[^\/]+\/?$/, "", folder) || folder == "") { print $1, $2, ""; next }
      key = $1 OFS folder
      if (!((key, $2) in seen)) { seen[key, $2] = 1; count[key]++; only[key] = $2 }
    }
    END { for (key in count) if (count[key] > 1) print key " (" count[key] ")", ""; else { split(key, parts, OFS); print parts[1], only[key], "" } }
  ' | LC_ALL=C sort -u -t "$LINK_TAB" -k1,1n -k2,2 -k3,3
}

# Each planned change, as a line.
core.system.link.console::print_changes() {
  local kind text note
  while IFS="$LINK_TAB" read -r kind text note; do
    case "$kind" in
      1) framework.console.output::entry green "$UI_MARK_ADDED" "$text" "$note" ;;
      2 | 3) framework.console.output::entry yellow "$UI_MARK_CHANGED" "$text" "$note" ;;
      4) framework.console.output::entry red "$UI_MARK_TAKEN" "$text" "$note" ;;
      5) framework.console.output::entry red "$UI_MARK_REMOVED" "$text" "$note" ;;
      6) framework.console.output::entry yellow "$UI_MARK_UNCHANGED" "$text" "$note" ;;
      7) framework.console.output::entry dim "$UI_MARK_UNCHANGED" "$text" "$note" ;;
    esac
  done < <(core.system.link.console::plan_rows | core.system.link.console::folded "$LINK_VERBOSE")
}

# What the changes are for: "Linking dotHey to Claude Code, Codex and Pi:", or
# the one plugin whose links they are.
core.system.link.console::plan_title() {
  local subject="${LINK_ONLY_GROUP:-dotHey}" chosen id names="" last=""
  if [ "$LINK_ONLY_MODE" = unlink ]; then
    printf 'Unlinking %s:\n' "$subject"
    return
  fi
  chosen=$(hey::state setup.harnesses "[]" 2>/dev/null) || chosen="[]"
  while IFS= read -r id; do
    core.harnesses.harness::exists "$id" || continue
    names="$names${last:+${names:+, }$last}"
    last=$(core.harnesses.harness::data "$id" .name)
  done < <(framework.helpers.json::values "$chosen" '.[]')
  printf 'Linking %s%s:\n' "$subject" "${last:+ to ${names:+$names and }$last}"
}

core.system.link.console::print_notices() {
  core.system.link.console::print_warnings
  core.system.link.console::print_overridable
}

core.system.link.console::print_warnings() {
  local index
  for index in ${LINK_NOTICES[@]+"${!LINK_NOTICES[@]}"}; do
    framework.console.output::warn "${LINK_NOTICES[$index]}"
  done
}

core.system.link.console::print_overridable() {
  [ "$LINK_OVERRIDABLE" -eq 0 ] \
    || framework.console.output::next "To replace the $LINK_OVERRIDABLE taken destination(s) above, run ${LINK_OVERWRITE_COMMAND:-bash hey link} --overwrite (files are backed up first)."
}

core.system.link.console::print_errors() {
  local message
  for message in ${LINK_ERRORS[@]+"${LINK_ERRORS[@]}"}; do
    if [ "${message#*"$LINK_TAB"}" != "$message" ]; then
      framework.console.output::error "${message%%"$LINK_TAB"*}" "${message#*"$LINK_TAB"}"
    else
      framework.console.output::error "$message"
    fi
  done
  LINK_ERRORS=()
}

# The planned changes as JSON: each link, append, and seed that changes
# something or is skipped, and how many destinations are taken.
core.system.link.console::print_json_plan() {
  local index changes=""
  ! $LINK_SEED_USER || changes=$(core.system.link.console::json_change create "$(hey::relative "$USER_EXAMPLE_FILE")" "$DOTHEY_NAME/USER.md")
  for index in ${LINK_ACTIONS[@]+"${!LINK_ACTIONS[@]}"}; do
    core.system.link.service::is_change "${LINK_ACTIONS[$index]}" || [ "${LINK_ACTIONS[$index]}" = skip ] || continue
    changes="$changes${changes:+,}$(core.system.link.console::json_change "${LINK_ACTIONS[$index]}" "$(hey::relative "${LINK_ORIGINS[$index]}")" "${LINK_LABELS[$index]}")"
  done
  for index in ${LINK_APPEND_ACTIONS[@]+"${!LINK_APPEND_ACTIONS[@]}"}; do
    core.system.link.service::is_change "${LINK_APPEND_ACTIONS[$index]}" || continue
    changes="$changes${changes:+,}$(core.system.link.console::json_change "${LINK_APPEND_ACTIONS[$index]}" "$(hey::relative "${LINK_APPEND_ORIGINS[$index]}")" "${LINK_APPEND_LABELS[$index]}")"
  done
  printf '{"changes":[%s],"taken":%s}\n' "$changes" "$LINK_OVERRIDABLE"
}

core.system.link.console::json_change() {
  printf '{"action":%s,"origin":%s,"destination":%s}' "$(framework.helpers.json::string "$1")" "$(framework.helpers.json::string "$2")" "$(framework.helpers.json::string "$3")"
}

# What was done, as JSON counts.
core.system.link.console::print_json_result() {
  printf '{"linked":%s,"removed":%s,"appended":%s,"takenBack":%s,"skipped":%s,"failed":%s}\n' \
    "$LINK_LINKED" "$LINK_REMOVED" "$LINK_APPENDED" "$LINK_UNAPPENDED" "$LINK_SKIPPED" "$LINK_FAILURES"
}

# What was done, its non-zero counts only.
core.system.link.console::print_result() {
  local warning counts=() count label
  core.system.link.console::print_errors
  for count in "$LINK_LINKED|linked" "$LINK_REMOVED|removed" "$LINK_APPENDED|appended" "$LINK_UNAPPENDED|taken back" "$LINK_SKIPPED|skipped"; do
    label="${count#*|}"
    count="${count%%|*}"
    [ "$count" -eq 0 ] || counts+=("$count $label")
  done
  label=$(IFS='|'; printf '%s' "${counts[*]-}")
  label="${label//|/ $UI_SEPARATOR }"
  if [ "$LINK_FAILURES" -eq 0 ]; then
    framework.console.output::success "Done${label:+: $label}."
  else
    framework.console.output::error "$(framework.helpers.text::plural "$LINK_FAILURES" change) failed${label:+ ($label)}."
  fi
  for warning in ${LINK_WARNINGS[@]+"${LINK_WARNINGS[@]}"}; do
    framework.console.output::warn "$warning"
  done
}

# Shows the planned changes, then applies them once agreed: with -y
# (<confirmed>), or at the prompt. With --preview (<preview>), or with no one
# to ask, it stops after showing them, having changed nothing. <command> is
# what applies them.
core.system.link.console::confirm_changes() {
  local confirmed="$1" preview="$2" command="$3"
  framework.console.output::line "$(core.system.link.console::plan_title)"
  framework.console.output::line
  core.system.link.console::print_changes
  framework.console.output::line
  core.system.link.console::print_warnings
  ! $LINK_VERBOSE || core.system.link.console::print_overridable
  if ! $preview && ! $confirmed && ! framework.console.prompt::can_ask; then
    framework.console.output::line "No one at a terminal to confirm, so this is only a preview."
    preview=true
  fi
  if $preview; then
    framework.console.output::line "Preview only — nothing changed."
    framework.console.output::next "To apply it: $OUTPUT_MANUAL_RUN $command"
    exit 0
  fi
  if $confirmed; then
    framework.console.output::line "Applying (-y)…"
  else
    framework.console.prompt::confirm_or_exit "Apply?" y "$command"
  fi
}

# plugins:link and plugins:unlink: <plugin>'s links alone, <mode> link (its
# waiting links applied, then moved to active) or unlink (its active links
# taken back, then moved to "inactive"), previewed and confirmed as link does.
core.system.link.console::plugin_links() {
  local mode="$1" plugin="" overwrite=false preview=false confirmed=false state to command
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --overwrite | --force) overwrite=true ;;
      --preview | --dry-run) preview=true ;;
      -y | --yes) confirmed=true ;;
      -*) framework.console.args::unexpected "$1" ;;
      *) [ -z "$plugin" ] || framework.console.args::unexpected "$1"; plugin="$1" ;;
    esac
    shift
  done
  [ -n "$plugin" ] || framework.console.args::invalid "Which plugin? Please give it as <owner>/<name>."
  guards::plugin_name "$plugin" || framework.console.args::invalid "\"$plugin\" isn't a plugin name; please use <owner>/<name>."
  ! $confirmed || guards::skip_confirmation \
    || framework.console.output::fail_as "$EXIT_PRECONDITION" "-y only works in a terminal, so nothing changed unseen." "$OUTPUT_MANUAL_RUN bash hey plugins:$mode $plugin"
  core.system.link.service::has_map \
    || framework.console.output::fail_as "$EXIT_PRECONDITION" "$(hey::relative "$SETTINGS_FILE") has no links yet." "Please run bash hey link first."
  state=$(core.system.link.service::group_state "$plugin")
  if [ "$mode" = link ]; then
    to=active
    [ "$state" != active ] || framework.console.output::fail_as "$EXIT_PRECONDITION" "$plugin's links are already linked, with none waiting." "To link them again: bash hey link"
    [ "$state" != both ] || $overwrite \
      || framework.console.output::fail_as "$EXIT_PRECONDITION" "$plugin's links are already linked; new ones wait under \"inactive\"." "To take the new ones: bash hey plugins:link $plugin --overwrite"
  else
    to=inactive
    [ "$state" != inactive ] || framework.console.output::fail_as "$EXIT_PRECONDITION" "$plugin's links aren't linked." "To link them: bash hey plugins:link $plugin"
    [ "$state" != both ] || $overwrite \
      || framework.console.output::fail_as "$EXIT_PRECONDITION" "$plugin also has links waiting under \"inactive\"." "To replace them: bash hey plugins:unlink $plugin --overwrite"
  fi
  [ "$state" != none ] || framework.console.output::fail_as "$EXIT_NOT_FOUND" "$plugin has no links in $(hey::relative "$SETTINGS_FILE")." "See the plugins: bash hey plugins:list"
  LINK_ONLY_GROUP="$plugin"
  LINK_ONLY_MODE="$mode"
  LINK_OVERWRITE_COMMAND="bash hey plugins:$mode $plugin"
  core.system.link.service::plan "$overwrite" ""
  core.system.link.service::count_changes
  core.system.link.console::print_errors
  [ "$LINK_FAILURES" -eq 0 ] || exit "$EXIT_FAILURE"
  command="bash hey plugins:$mode $plugin$(! $overwrite || printf ' --overwrite')"
  if [ "$LINK_CHANGES" -gt 0 ]; then
    core.system.link.console::confirm_changes "$confirmed" "$preview" "$command"
    core.system.link.service::apply
  elif $preview; then
    framework.console.output::line "Preview only — nothing to change on disk; $plugin's links would move to \"$to\"."
    return 0
  fi
  core.system.link.service::move_group "$plugin" "$to" "$overwrite"
  core.system.link.console::print_result
  [ "$LINK_FAILURES" -eq 0 ] || exit "$EXIT_FAILURE"
  if [ "$to" = active ]; then
    framework.console.output::detail "$plugin's links are now active."
  else
    framework.console.output::detail "$plugin's links are now under \"inactive\"."
  fi
}
