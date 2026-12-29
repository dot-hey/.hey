# shellcheck shell=bash

# @tags runtime

set_up() {
  project::new
}

# --- Modules

test_modules_load_by_their_dotted_path() {
  mkdir -p "$DOTHEY/.plugins/acme/tools"
  printf 'plugins.acme.tools.greet::greet() { printf "hi %%s" "$1"; }\n' > "$DOTHEY/.plugins/acme/tools/greet.sh"
  core 'hey::use framework.helpers.text plugins.acme.tools.greet
    plugins.acme.tools.greet::greet "$(framework.helpers.text::slug "Dotted Path")"'
  assert_same "hi dotted-path" "$OUTPUT"
}

test_unknown_modules_stop_the_run() {
  local module
  for module in text tools.missing tools..fs acme.tools.greet core.nothing.here; do
    UNKNOWN_IS_EXPECTED=1 core 'hey::use "$1"; echo went on' "$module"
    assert_status 1 "$module"
    assert_empty "$OUTPUT"
  done
}

# Loads <module> from a file in .core/<home>.
load_from() {
  printf 'hey::use %s\necho loaded\n' "$2" > "$DOTHEY/.core/$1/probe.sh"
  core '. "$CORE_DIR/$1/probe.sh"' "$1"
}

test_core_modules_keep_to_themselves_and_the_framework() {
  local home module
  while read -r home module; do
    load_from "$home" "$module"
    assert_status 1 "$module from $home"
    assert_contains "may not use $module" "$ERRORS"
  done <<'CASES'
modules/notes core.modules.tasks.service
system/link core.system.plugins.service
framework/helpers framework.integrations.github.internal.route
CASES
  load_from modules/notes core.modules.notes.service
  assert_same loaded "$OUTPUT"
  load_from modules/notes framework.helpers.text
  assert_same loaded "$OUTPUT"
}

# --- What's sealed

test_the_runtime_and_its_guards_are_read_only() {
  local code
  project::new genuine
  for code in 'guards::link_destination() { :; }' 'hey::use() { :; }' 'kernel::run() { :; }' 'paths::plugins() { :; }' \
    SETTINGS_FILE=/elsewhere HOST_ENV_FILE=/elsewhere \
    'hey::use core.system.link.service; core.system.link.service::plan() { :; }' \
    'hey::use core.system.link.service; HEY_LOADED_MODULES=" "; hey::use core.system.link.service'; do
    core "$code; echo went on"
    assert_status 1 "$code"
    assert_contains readonly "$ERRORS" "$code"
    assert_empty "$OUTPUT"
  done
}

# --- Temporary files

test_temporary_files_fall_back_into_dothey_and_go_with_the_run() {
  run env TMPDIR=/nonexistent bash -c '. "$1/.core/system/boot.sh"; hey::use framework.helpers.fs
    framework.helpers.fs::make_temp_dir work; framework.helpers.fs::make_temp_file note
    [ -d "$work" ] && [ -f "$note" ] && printf "%s\n" "$work" "$note"' fallback "$DOTHEY"
  assert_succeeded
  assert_string_starts_with "$DOTHEY/.core/.tmp/" "$(sed -n 1p <<< "$OUTPUT")"
  assert_string_starts_with "$DOTHEY/.core/.tmp/" "$(sed -n 2p <<< "$OUTPUT")"
  assert_absent "$DOTHEY/.core/.tmp"
  assert_absent "$PROJECT/.dothey_tmp"
  run env TMPDIR=/nonexistent bash ./hey notes:create idea
  assert_succeeded
  assert_absent "$DOTHEY/.core/.tmp"
  assert_absent "$PROJECT/.dothey_tmp"
}

test_a_temporary_file_takes_the_fallback_it_is_given() {
  run env TMPDIR=/nonexistent bash -c '. "$1/.core/system/boot.sh"; hey::use framework.helpers.fs
    framework.helpers.fs::make_temp_file note "$2"; printf "%s" "$note"' fallback "$DOTHEY" "$SCRATCH/elsewhere"
  assert_string_starts_with "$SCRATCH/elsewhere/" "$OUTPUT"
  assert_absent "$SCRATCH/elsewhere"
}

test_an_exit_task_runs_its_arguments_as_words_never_as_code() {
  core 'hey::on_exit printf "%s\n" "\$(touch \"$1\"); touch \"$1\""' "$SCRATCH/ran"
  assert_contains '$(touch' "$OUTPUT"
  assert_absent "$SCRATCH/ran"
}

# --- The policy predicates

test_an_archive_may_not_leave_its_folder() {
  mkdir -p "$SCRATCH/repo/src"
  : > "$SCRATCH/repo/src/plugin.json"
  : > "$SCRATCH/escape"
  tar -czf "$SCRATCH/good.tar.gz" -C "$SCRATCH/repo" src
  tar -czPf "$SCRATCH/absolute.tar.gz" -C "$SCRATCH/repo" src "$SCRATCH/escape"
  tar -czPf "$SCRATCH/climbing.tar.gz" -C "$SCRATCH/repo" src ../escape
  core 'for archive in good absolute climbing missing; do
      guards::archive "$1/$archive.tar.gz" && echo "$archive taken" || echo "$archive refused"
    done' "$SCRATCH"
  assert_same $'good taken\nabsolute refused\nclimbing refused\nmissing refused' "$OUTPUT"
}

test_only_what_is_inside_dothey_may_be_linked_out() {
  core 'for path in "$DOTHEY_ROOT/RULES.md" "$DOTHEY_ROOT" "$BASE/README.md" "$DOTHEY_ROOT-other/RULES.md"; do
      guards::link_origin "$path" && echo taken || echo refused
    done'
  assert_same $'taken\nrefused\nrefused\nrefused' "$OUTPUT"
}

test_only_dotheys_own_call_skips_a_confirmation_off_a_terminal() {
  core 'guards::skip_confirmation'
  assert_succeeded
  HEY_INTERNAL_CALL="" core 'guards::skip_confirmation'
  assert_status 1
}
